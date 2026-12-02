#!/bin/bash
# Ace 5 (giulia / SM8650): fix CPU frequency domains and add a load governor.
set -euo pipefail

ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
TARGETS=(
  "$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_cpufreq.c"
  "$ROOT/xnu/files/bsd/dev/redwood_cpufreq.c"
)
STAMP=$(date +%Y%m%d-%H%M%S)

for F in "${TARGETS[@]}"; do
  [ -f "$F" ] || { echo "MISSING $F"; exit 1; }
  cp -a "$F" "$F.bak.precpufreq.$STAMP"
done

cat > /tmp/redwood_cpufreq.giulia.c <<'EOF'
/*
 * CPU clock control for OnePlus Ace 5 (giulia / SM8650 / pineapple).
 *
 * The file name is historical (it came from the POCO X5 Pro port).  The
 * register layout is the Linux "qcom,cpufreq-epss" one, but the register
 * addresses and the CPU-to-domain map must come from the phone's own device
 * tree.  The Ace 5 tree says:
 *
 *   qcom,cpufreq-hw {
 *     compatible = "qcom,cpufreq-epss";
 *     reg = <0x17d91000 0x1000 0x17d92000 0x1000
 *            0x17d93000 0x1000 0x17d94000 0x1000>;
 *   };
 *
 *   cpu@0/100 -> domain 0 (little)
 *   cpu@200/300/400 -> domain 3 (gold)
 *   cpu@500/600 -> domain 1 (gold)
 *   cpu@700 -> domain 2 (prime)
 *
 * Boot args:
 *   cpufreq=0   disabled (the old default: bootloader frequency)
 *   cpufreq=1   raise every used domain to its top row and keep it there
 *   cpufreq=2   dynamic: start high, then follow per-domain load
 *   cpufreq=3   only dump the hardware LUT and current state
 *   cpufreq_ms=N  governor sample period, default 20 ms
 *
 * The hardware owns the clock-source and voltage switch: writing a row index
 * to PERF_STATE is all the OS has to do.  When per-core DCVS is enabled the
 * following PERF_STATE registers (0x324, 0x328, ...) carry one index per core
 * in the domain, as in Linux qcom-cpufreq-hw.c.
 */
#include <kern/clock.h>
#include <kern/thread.h>
#include <os/atomic_private.h>
#include <libkern/libkern.h>
#include <mach/mach_types.h>
#include <machine/machine_routines.h>
#include <pexpert/pexpert.h>
#include <sys/redwood_input.h>
#include <sys/systm.h>
#include <vm/vm_kern.h>

extern vm_offset_t ml_io_map(vm_offset_t phys_addr, vm_size_t size);
extern vm_offset_t ml_io_map_wcomb(vm_offset_t phys_addr, vm_size_t size);
extern void loader_log_putc(char c);
extern void redwood_tl(const char *format, ...) __printflike(1, 2);
extern bool ml_cpu_idle_time(int cpu_id, uint64_t *idle);

/*
 * The loader's log as well: this runs early.  With interrupts off (on the way
 * back to the loader) only the loader's log is written.
 */
static void
tell(const char *format, ...) __printflike(1, 2);

static void
tell(const char *format, ...)
{
	char line[256];
	va_list list;

	va_start(list, format);
	vsnprintf(line, sizeof(line), format, list);
	va_end(list);
	for (const char *c = line; *c != 0; c++) {
		loader_log_putc(*c);
	}
	if (ml_get_interrupts_enabled()) {
		printf("%s", line);
	}
}

/* qcom,cpufreq-epss register map (Linux v6.1 drivers/cpufreq/qcom-cpufreq-hw.c). */
#define EPSS_PHYS               0x17d91000UL
#define EPSS_DOMAIN_SIZE        0x1000UL
#define EPSS_DOMAINS            4
#define EPSS_ENABLE             0x000
#define EPSS_DOMAIN_STATE       0x020
#define EPSS_DCVS_CTRL          0x0b0
#define EPSS_FREQ_TABLE         0x100
#define EPSS_VOLT_TABLE         0x200
#define EPSS_INTR_CLR           0x308
#define EPSS_PERF_STATE         0x320
#define EPSS_TABLE_ROWS         40
#define XO_KHZ                  19200u
#define ALTERNATE_KHZ           300000u         /* alternate clock / CLK_HW_DIV(2) */

#define LUT_SRC_SHIFT           30
#define LUT_L_VAL_MASK          0xffu
#define LUT_CORE_COUNT_SHIFT    16
#define LUT_CORE_COUNT_MASK     0x7u
#define LUT_TURBO_IND           1u

struct epss_lut {
	uint32_t khz[EPSS_TABLE_ROWS];
	uint32_t count;
	uint32_t top;           /* fastest row with core_count != 1 */
	uint32_t raw[EPSS_TABLE_ROWS];
};

static vm_offset_t epss_base[EPSS_DOMAINS];
static struct epss_lut epss_lut[EPSS_DOMAINS];
static uint32_t epss_cores[EPSS_DOMAINS];
static uint32_t epss_current[EPSS_DOMAINS];
static bool epss_per_core[EPSS_DOMAINS];

static inline uint32_t
rd32(vm_offset_t address)
{
	return *(volatile uint32_t *)address;
}

static inline void
wr32(vm_offset_t address, uint32_t value)
{
	*(volatile uint32_t *)address = value;
}

/* The frequency domain of a core, by its MPIDR affinity level 1 (DT reg[1]). */
static uint32_t
domain_of(uint32_t phys_id)
{
	switch ((phys_id >> 8) & 0xff) {
	case 0:
	case 1:
		return 0;
	case 2:
	case 3:
	case 4:
		return 3;
	case 5:
	case 6:
		return 1;
	default:
		return 2;
	}
}

static void
read_lut(uint32_t domain)
{
	struct epss_lut *lut = &epss_lut[domain];
	vm_offset_t base = epss_base[domain];
	uint32_t prev = 0, top_khz = 0;

	bzero(lut, sizeof(*lut));
	for (uint32_t row = 0; row < EPSS_TABLE_ROWS; row++) {
		uint32_t entry = rd32(base + EPSS_FREQ_TABLE + 4 * row);
		uint32_t lval = entry & LUT_L_VAL_MASK;
		uint32_t core_count = (entry >> LUT_CORE_COUNT_SHIFT) & LUT_CORE_COUNT_MASK;
		uint32_t khz = (entry >> LUT_SRC_SHIFT) ? XO_KHZ * lval : ALTERNATE_KHZ;

		/* Linux ends the LUT when a frequency repeats. */
		if (row > 0 && khz == prev) {
			break;
		}
		lut->raw[row] = entry;
		lut->khz[row] = khz;
		lut->count = row + 1;
		prev = khz;
		if (core_count != LUT_TURBO_IND && khz > top_khz) {
			top_khz = khz;
			lut->top = row;
		}
	}
	if (lut->count == 0) {
		lut->count = 1;
		lut->top = 0;
	}
}

static void
dump_domain(uint32_t domain)
{
	struct epss_lut *lut = &epss_lut[domain];
	vm_offset_t base = epss_base[domain];
	uint32_t enable = rd32(base + EPSS_ENABLE);
	uint32_t dcvs = rd32(base + EPSS_DCVS_CTRL);
	uint32_t state = rd32(base + EPSS_DOMAIN_STATE);
	uint32_t now = rd32(base + EPSS_PERF_STATE);

	tell("cpufreq: group %u: %u of our cores, enable=%#x dcvs=%#x state=%#x perf=%u\n",
	    domain, epss_cores[domain], enable, dcvs, state, now);
	for (uint32_t row = 0; row < lut->count; row++) {
		tell("cpufreq: group %u row %2u: %#08x  %4u MHz%s%s\n", domain, row, lut->raw[row],
		    lut->khz[row] / 1000, row == lut->top ? " [top]" : "",
		    ((lut->raw[row] >> LUT_CORE_COUNT_SHIFT) & LUT_CORE_COUNT_MASK) == LUT_TURBO_IND ? " [boost]" : "");
	}
}

static void
apply_index(uint32_t domain, uint32_t row)
{
	struct epss_lut *lut = &epss_lut[domain];
	vm_offset_t base = epss_base[domain];

	if (row >= lut->count) {
		row = lut->top;
	}
	wr32(base + EPSS_PERF_STATE, row);
	if (epss_per_core[domain]) {
		for (uint32_t i = 1; i < epss_cores[domain]; i++) {
			wr32(base + EPSS_PERF_STATE + 4 * i, row);
		}
	}
	epss_current[domain] = row;
}

static uint32_t
choose_row(uint32_t domain, uint32_t busy_percent)
{
	struct epss_lut *lut = &epss_lut[domain];
	uint32_t top = lut->top;
	uint32_t want_percent, want_khz;

	/* A shared domain follows its busiest core, not its average. */
	if (busy_percent >= 70) {
		want_percent = 100;
	} else if (busy_percent >= 45) {
		want_percent = 85;
	} else if (busy_percent >= 20) {
		want_percent = 70;
	} else {
		/* A high floor keeps touch and UI wakeups from feeling slow. */
		want_percent = 55;
	}
	want_khz = lut->khz[top] * want_percent / 100;
	for (uint32_t row = 0; row <= top; row++) {
		if (lut->khz[row] >= want_khz) {
			return row;
		}
	}
	return top;
}

/* How fast a simple loop runs, in thousands of iterations per millisecond. */
static uint32_t
loop_speed(void)
{
	volatile uint64_t sink = 0;
	uint64_t start = mach_absolute_time(), nanos;

	for (uint32_t i = 0; i < 2000000; i++) {
		sink += i;
	}
	absolutetime_to_nanoseconds(mach_absolute_time() - start, &nanos);
	return nanos ? (uint32_t)(2000000ULL * 1000 / nanos) : 0;
}

/*
 * Boot-arg membench=1: how fast this processor reads, writes and copies memory,
 * in MB a second (32 MB at a time, far more than any cache).
 */
static void
memory_bench(void)
{
	const vm_size_t size = 32u << 20;
	vm_offset_t a = 0, b = 0;
	uint64_t began, ns[3] = { 0, 0, 0 };
	volatile uint64_t sum = 0;

	if (kmem_alloc(kernel_map, &a, size, KMA_KOBJECT | KMA_DATA, VM_KERN_MEMORY_DIAG) != KERN_SUCCESS ||
	    kmem_alloc(kernel_map, &b, size, KMA_KOBJECT | KMA_DATA, VM_KERN_MEMORY_DIAG) != KERN_SUCCESS) {
		printf("membench: no memory\n");
		return;
	}
	memset((void *)a, 1, size);
	memset((void *)b, 2, size);
	for (int round = 0; round < 4; round++) {
		uint64_t t;

		began = mach_absolute_time();
		memset((void *)a, round, size);
		absolutetime_to_nanoseconds(mach_absolute_time() - began, &t);
		ns[0] += t;
		began = mach_absolute_time();
		for (const uint64_t *p = (const uint64_t *)b, *end = (const uint64_t *)(b + size); p < end; p += 8) {
			sum += p[0] + p[1] + p[2] + p[3] + p[4] + p[5] + p[6] + p[7];
		}
		absolutetime_to_nanoseconds(mach_absolute_time() - began, &t);
		ns[1] += t;
		began = mach_absolute_time();
		memcpy((void *)b, (const void *)a, size);
		absolutetime_to_nanoseconds(mach_absolute_time() - began, &t);
		ns[2] += t;
	}
	tell("membench: on core %llu: writing %llu MB/s, reading %llu MB/s, copying %llu MB/s\n",
	    (__builtin_arm_rsr64("MPIDR_EL1") >> 8) & 0xff, 4ull * (size >> 20) * 1000000000ull / ns[0],
	    4ull * (size >> 20) * 1000000000ull / ns[1], 4ull * (size >> 20) * 1000000000ull / ns[2]);
	kmem_free(kernel_map, a, size);
	kmem_free(kernel_map, b, size);
}

/* Boot-arg cpuload=MS: report each core's busy percentage every MS ms. */
static uint32_t load_every_ms;

static void
load_thread(void *arg __unused, wait_result_t wr __unused)
{
	const ml_topology_info_t *topology = ml_get_topology_info();
	uint64_t idle_before[MAX_CPUS] = { 0 }, then = mach_absolute_time();

	for (;;) {
		char line[192];
		int at;
		uint64_t now, us;

		delay_for_interval(load_every_ms, NSEC_PER_MSEC);
		now = mach_absolute_time();
		absolutetime_to_nanoseconds(now, &us);
		at = snprintf(line, sizeof(line), "tl: u at %llu", us / 1000);
		for (unsigned int i = 0; i < topology->num_cpus && i < MAX_CPUS; i++) {
			uint64_t idle = 0, busy;

			if (!ml_cpu_idle_time((int)i, &idle)) {
				continue;
			}
			busy = (now - then) > (idle - idle_before[i]) ? (now - then) - (idle - idle_before[i]) : 0;
			idle_before[i] = idle;
			if (at < (int)sizeof(line) - 12) {
				at += snprintf(line + at, sizeof(line) - at, " %u:%llu", (topology->cpus[i].phys_id >> 8) & 0xff,
				    100 * busy / (now - then));
			}
		}
		then = now;
		redwood_tl("%s\n", line);
	}
}

static void
load_start(void)
{
	thread_t thread;

	if (!PE_parse_boot_argn("cpuload", &load_every_ms, sizeof(load_every_ms)) || load_every_ms == 0) {
		return;
	}
	if (kernel_thread_start(load_thread, NULL, &thread) == KERN_SUCCESS) {
		thread_deallocate(thread);
	}
}

/* Dynamic governor: sample per-core idle time and set one row per domain. */
static uint32_t governor_ms = 20;

static void
governor_thread(void *arg __unused, wait_result_t wr __unused)
{
	const ml_topology_info_t *topology = ml_get_topology_info();
	uint64_t idle_before[MAX_CPUS] = { 0 }, then = mach_absolute_time();

	for (;;) {
		uint32_t busy[EPSS_DOMAINS] = { 0 };
		uint64_t now, elapsed;

		delay_for_interval(governor_ms, NSEC_PER_MSEC);
		now = mach_absolute_time();
		elapsed = now - then;
		if (elapsed == 0) {
			continue;
		}
		for (unsigned int i = 0; i < topology->num_cpus && i < MAX_CPUS; i++) {
			uint64_t idle = 0, busy_ns;
			uint32_t domain, percent;

			if (!ml_cpu_idle_time((int)i, &idle)) {
				continue;
			}
			domain = domain_of(topology->cpus[i].phys_id);
			busy_ns = elapsed > (idle - idle_before[i]) ? elapsed - (idle - idle_before[i]) : 0;
			idle_before[i] = idle;
			percent = (uint32_t)(100 * busy_ns / elapsed);
			if (percent > busy[domain]) {
				busy[domain] = percent;
			}
		}
		for (uint32_t domain = 0; domain < EPSS_DOMAINS; domain++) {
			uint32_t row;

			if (epss_cores[domain] == 0) {
				continue;
			}
			row = choose_row(domain, busy[domain]);
			if (row != epss_current[domain]) {
				apply_index(domain, row);
			}
		}
		then = now;
	}
}

static void
governor_start(void)
{
	thread_t thread;

	PE_parse_boot_argn("cpufreq_ms", &governor_ms, sizeof(governor_ms));
	if (governor_ms < 5) {
		governor_ms = 5;
	} else if (governor_ms > 200) {
		governor_ms = 200;
	}
	if (kernel_thread_start(governor_thread, NULL, &thread) == KERN_SUCCESS) {
		thread_deallocate(thread);
	}
}

/* The same condition as the memory vote: the addresses are this phone's. */
static bool
cpufreq_wanted(void)
{
	uint32_t on = 0;

	return PE_parse_boot_argn("cpufreq", &on, sizeof(on)) && on != 0;
}

/*
 * Memory bandwidth.  Ace 5's command DB is at 0x81c60000 and the apps_rsc
 * DRV2 used for votes is at 0x17a20000 (both from the phone's device tree and
 * the already verified touch power code), not the redwood addresses.
 */
#define CMD_DB_PHYS             0x81c60000UL
#define CMD_DB_SIZE             0x20000UL
#define CMD_DB_BCM              5
#define RSC_PHYS                0x17a20000UL
#define RSC_SIZE                0x10000UL
#define RSC_TCS(n, reg)         (0xd00 + 0x2a0 * (n) + (reg))
#define RSC_TCS_COUNT           9
#define RSC_CMDS                16

struct cmd_db_slave {
	uint16_t id, header_offset, data_offset, count, version, reserved[3];
};
struct cmd_db_header {
	uint32_t version;
	uint8_t magic[4];
	struct cmd_db_slave slave[8];
	uint32_t checksum, reserved;
	uint8_t data[];
};
struct cmd_db_entry {
	char id[8];
	uint32_t priority[2];
	uint32_t address;
	uint16_t length, offset;
};
struct cmd_db_bcm {
	uint32_t unit;
	uint16_t width;
	uint8_t vcd, reserved;
};

static void
ddr_look(void)
{
	const struct cmd_db_header *db = (const struct cmd_db_header *)ml_io_map_wcomb(CMD_DB_PHYS, CMD_DB_SIZE);

	if (db->magic[0] != 0xdb || db->magic[1] != 0x30 || db->magic[2] != 0x03 || db->magic[3] != 0x0c) {
		tell("ddr: no command database\n");
		return;
	}
	for (unsigned s = 0; s < 8; s++) {
		const struct cmd_db_slave *slave = &db->slave[s];
		const struct cmd_db_entry *entry = (const struct cmd_db_entry *)(db->data + slave->header_offset);

		if (slave->id != CMD_DB_BCM || slave->header_offset >= CMD_DB_SIZE - 0x1000 || slave->count > 512) {
			continue;
		}
		for (unsigned i = 0; i < slave->count; i++) {
			struct cmd_db_bcm aux = { 0 };
			char name[9] = { 0 };

			memcpy(name, entry[i].id, 8);
			if (entry[i].length >= sizeof(aux) && slave->data_offset + entry[i].offset + sizeof(aux) < CMD_DB_SIZE - 0x40) {
				memcpy(&aux, db->data + slave->data_offset + entry[i].offset, sizeof(aux));
			}
			tell("ddr: BCM %-8s at %#x: unit %u, width %u, vcd %u (aux %u bytes)\n", name, entry[i].address, aux.unit,
			    aux.width, aux.vcd, entry[i].length);
		}
	}
}

static void
ddr_slots(void)
{
	vm_offset_t rsc = ml_io_map(RSC_PHYS, RSC_SIZE);

	for (unsigned t = 0; t < RSC_TCS_COUNT; t++) {
		uint32_t enabled = rd32(rsc + RSC_TCS(t, 0x1c));

		for (unsigned c = 0; c < RSC_CMDS; c++) {
			uint32_t msgid = rd32(rsc + RSC_TCS(t, 0x30 + 20 * c));
			uint32_t address = rd32(rsc + RSC_TCS(t, 0x34 + 20 * c));
			uint32_t data = rd32(rsc + RSC_TCS(t, 0x38 + 20 * c));

			if (address == 0 && data == 0) {
				continue;
			}
			tell("ddr: slot set %u (%s) command %u%s: message %#x, address %#x, data %#x%s\n", t,
			    t < 2 ? "active" : t < 5 ? "sleep" : t < 8 ? "wake" : "control", c, enabled & (1u << c) ? " (on)" : "",
			    msgid, address, data, (address >> 16 & 0xf) == CMD_DB_BCM ? " <- a BCM" : "");
		}
	}
}

#define BCM_COMMIT              (1u << 30)
#define BCM_VALID               (1u << 29)
#define BCM_VOTE(x, y)          (BCM_COMMIT | BCM_VALID | ((uint32_t)(x) & 0x3fff) << 14 | ((uint32_t)(y) & 0x3fff))
#define TCS_REG(reg)            (ddr_rsc + 0xd00 + (reg))
#define BCM_ACV_APPS            8
#define DDR_REST                1024

static vm_offset_t ddr_rsc;
static uint32_t ddr_mc0, ddr_sh0, ddr_acv;
static bool ddr_voted;

static uint32_t
cmd_db_address(const char *name)
{
	const struct cmd_db_header *db = (const struct cmd_db_header *)ml_io_map_wcomb(CMD_DB_PHYS, CMD_DB_SIZE);
	char id[8] = { 0 };

	if (db->magic[0] != 0xdb || db->magic[1] != 0x30 || db->magic[2] != 0x03 || db->magic[3] != 0x0c) {
		return 0;
	}
	strlcpy(id, name, sizeof(id));
	for (unsigned s = 0; s < 8; s++) {
		const struct cmd_db_slave *slave = &db->slave[s];
		const struct cmd_db_entry *entry = (const struct cmd_db_entry *)(db->data + slave->header_offset);

		if (slave->id != CMD_DB_BCM || slave->header_offset >= CMD_DB_SIZE - 0x1000 || slave->count > 512) {
			continue;
		}
		for (unsigned i = 0; i < slave->count; i++) {
			if (memcmp(entry[i].id, id, sizeof(id)) == 0) {
				return entry[i].address;
			}
		}
	}
	return 0;
}

static bool
ddr_rpmh_write(const uint32_t *address, const uint32_t *data, unsigned count)
{
	uint32_t irq_enable = rd32(TCS_REG(0x00));
	bool done = false;

	for (int i = 0; rd32(TCS_REG(0x18)) == 0; i++) {
		if (i > 2000) {
			tell("ddr: RPMh: the command slots stay busy\n");
			return false;
		}
		delay_for_interval(100, NSEC_PER_USEC);
	}
	wr32(TCS_REG(0x14), rd32(TCS_REG(0x14)) & ~(1u << 24));
	wr32(TCS_REG(0x14), rd32(TCS_REG(0x14)) & ~(1u << 16));
	wr32(TCS_REG(0x08), 1);
	for (unsigned i = 0; i < count; i++) {
		wr32(TCS_REG(0x30 + 20 * i), 0x10008 | 0x100);
		wr32(TCS_REG(0x34 + 20 * i), address[i]);
		wr32(TCS_REG(0x38 + 20 * i), data[i]);
	}
	wr32(TCS_REG(0x10), (1u << count) - 1);
	wr32(TCS_REG(0x1c), (1u << count) - 1);
	wr32(TCS_REG(0x00), irq_enable | 1);
	wr32(TCS_REG(0x14), 1u << 16);
	wr32(TCS_REG(0x14), 1u << 16 | 1u << 24);
	for (int i = 0; i < 2000 && !done; i++) {
		done = (rd32(TCS_REG(0x04)) & 1) != 0;
		if (!done) {
			delay_for_interval(100, NSEC_PER_USEC);
		}
	}
	wr32(TCS_REG(0x14), rd32(TCS_REG(0x14)) & ~(1u << 24));
	wr32(TCS_REG(0x14), rd32(TCS_REG(0x14)) & ~(1u << 16));
	wr32(TCS_REG(0x1c), 0);
	wr32(TCS_REG(0x10), 0);
	wr32(TCS_REG(0x08), 1);
	wr32(TCS_REG(0x00), irq_enable);
	if (!done) {
		tell("ddr: RPMh: no answer to the vote\n");
	}
	return done;
}

static bool
ddr_vote(uint32_t vote)
{
	uint32_t address[3] = { ddr_mc0, ddr_sh0, ddr_acv };
	uint32_t data[3] = { BCM_VOTE(vote, vote), BCM_VOTE(vote, vote), BCM_VOTE(0, BCM_ACV_APPS) };

	return ddr_rpmh_write(address, data, 3);
}

static void
ddr_raise(void)
{
	uint32_t vote = 0x3fff;

	PE_parse_boot_argn("ddr_vote", &vote, sizeof(vote));
	ddr_mc0 = cmd_db_address("MC0");
	ddr_sh0 = cmd_db_address("SH0");
	ddr_acv = cmd_db_address("ACV");
	if (ddr_mc0 == 0 || ddr_sh0 == 0 || ddr_acv == 0 || vote == 0 || vote > 0x3fff) {
		tell("ddr: no vote (MC0 %#x, SH0 %#x, ACV %#x, vote %u)\n", ddr_mc0, ddr_sh0, ddr_acv, vote);
		return;
	}
	ddr_rsc = ml_io_map(RSC_PHYS, RSC_SIZE);
	ddr_voted = ddr_vote(vote);
	tell("ddr: memory bandwidth vote %u on MC0 (%#x) and SH0 (%#x)%s\n", vote, ddr_mc0, ddr_sh0, ddr_voted ? "" : ": FAILED");
}

void redwood_ddr_quiesce(void);

void
redwood_ddr_quiesce(void)
{
	uint32_t address[2] = { ddr_mc0, ddr_sh0 };
	uint32_t rest = DDR_REST, data[2];
	bool done;

	if (!ddr_voted) {
		return;
	}
	ddr_voted = false;
	PE_parse_boot_argn("ddr_rest", &rest, sizeof(rest));
	rest = MIN(rest, 0x3fff);
	data[0] = data[1] = rest != 0 ? BCM_VOTE(rest, rest) : BCM_COMMIT;
	done = ddr_rpmh_write(address, data, 2);
	tell("ddr: memory bandwidth vote %u for the loader: %s\n", rest, done ? "done" : "FAILED");
}

static void
epss_init(const ml_topology_info_t *topology)
{
	for (unsigned int i = 0; i < topology->num_cpus && i < MAX_CPUS; i++) {
		epss_cores[domain_of(topology->cpus[i].phys_id)]++;
	}
	for (uint32_t domain = 0; domain < EPSS_DOMAINS; domain++) {
		if (epss_cores[domain] == 0) {
			continue;
		}
		epss_base[domain] = ml_io_map(EPSS_PHYS + domain * EPSS_DOMAIN_SIZE, EPSS_DOMAIN_SIZE);
		epss_per_core[domain] = (rd32(epss_base[domain] + EPSS_DCVS_CTRL) & 1) != 0;
		read_lut(domain);
		dump_domain(domain);
	}
}

void
redwood_cpufreq_init(void)
{
	const ml_topology_info_t *topology = ml_get_topology_info();
	uint32_t enabled = 0, bench_mode = 0, here, before;

	load_start();
	enabled = 2;
	PE_parse_boot_argn("ddr", &enabled, sizeof(enabled));
	if (enabled == 1) {
		ddr_look();
		ddr_slots();
	} else if (enabled == 2 && cpufreq_wanted()) {
		ddr_raise();
	}

	if (!PE_parse_boot_argn("cpufreq", &enabled, sizeof(enabled)) || !enabled) {
		return;
	}
	epss_init(topology);
	if (enabled >= 3) {
		return;                 /* dump-only mode */
	}

	here = (uint32_t)(__builtin_arm_rsr64("MPIDR_EL1") >> 8) & 0xff;
	before = loop_speed();
	for (uint32_t domain = 0; domain < EPSS_DOMAINS; domain++) {
		if (epss_cores[domain] != 0) {
			apply_index(domain, epss_lut[domain].top);
		}
	}
	printf("cpufreq: on core %u a loop ran at %u, now at %u\n", here, before, loop_speed());
	if (enabled == 2) {
		governor_start();
	}

	if (PE_parse_boot_argn("membench", &bench_mode, sizeof(bench_mode))) {
		if (bench_mode == 1) {
			memory_bench();
		}
		/* membench=2 was a multi-core memory test; it is deliberately not
		 * started here any more: cpufreq=2 must not be mistaken for it. */
	}
}
EOF

for F in "${TARGETS[@]}"; do
  cp -f /tmp/redwood_cpufreq.giulia.c "$F"
  echo "PATCHED $F"
  sha256sum "$F"
done

# Update the header comment to match the new boot-arg meanings.
H=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/sys/redwood_input.h
[ -f "$H" ] && cp -a "$H" "$H.bak.precpufreq.$STAMP"
python3 - "$H" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
s=s.replace('/* boot-arg cpufreq=1: the phone\'s processor at full speed */',
            '/* boot-arg cpufreq=1: lock CPU at top; cpufreq=2: dynamic load governor */')
open(p,'w').write(s)
PY
echo "PATCH_DONE $STAMP"
