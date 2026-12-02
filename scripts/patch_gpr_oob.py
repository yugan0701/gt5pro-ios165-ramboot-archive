#!/usr/bin/env python3
"""Send GRAPH_OPEN through an APM-mapped shared-memory OOB payload (40-byte GPR packet)."""
import sys
p = sys.argv[1]
s = open(p).read()

old = "extern vm_offset_t ml_io_map(vm_offset_t phys_addr, vm_size_t size);\n"
new = old + "extern vm_offset_t ml_vtophys(vm_offset_t vaddr);\n"
assert old in s
s = s.replace(old, new, 1)

marker = "static void\ngpr_put(uint8_t *p, uint32_t *n, uint32_t v)\n{"
helpers = r'''static void
gpr_begin_raw(uint8_t *p, uint32_t *n, uint32_t src, uint32_t dst, uint32_t opcode)
{
	*n = 0;
	gpr_put(p, n, 0);
	gpr_put(p, n, 2u | (3u << 8));
	gpr_put(p, n, src);
	gpr_put(p, n, dst);
	gpr_put(p, n, 0x6d7a);
	gpr_put(p, n, opcode);
}

static bool
gpr_map_shm(uint64_t phys, uint32_t *handle)
{
	uint8_t p[64];
	uint32_t n = 0, w0;

	gpr_begin_raw(p, &n, 1, 1, 0x0100100C);       /* APM_CMD_SHARED_MEM_MAP_REGIONS */
	gpr_put(p, &n, 3u | (1u << 16));              /* pool id 3 (4K), one region */
	gpr_put(p, &n, 0);
	gpr_put(p, &n, (uint32_t)phys);
	gpr_put(p, &n, (uint32_t)(phys >> 32));
	gpr_put(p, &n, 4096);
	w0 = (6u << 4) | (n << 8);
	memcpy(p, &w0, 4);

	gpr_opcode = 0;
	gpr_word0 = 0;
	__atomic_store_n(&gpr_seen, false, __ATOMIC_RELEASE);
	if (glink_send(&glink.channel[CHANNEL_GPR], p, n) != 0) {
		tell("adsp: gpr: SHARED_MEM_MAP_REGIONS could not be sent\n");
		return false;
	}
	for (unsigned ms = 0; ms < 3000 && !__atomic_load_n(&gpr_seen, __ATOMIC_ACQUIRE); ms++)
		sleep_ms(1);
	if (gpr_opcode != 0x02001001) {
		tell("adsp: gpr: no SHARED_MEM_MAP_REGIONS answer (opcode %#x)\n", gpr_opcode);
		return false;
	}
	*handle = gpr_word0;
	tell("adsp: gpr: SHARED_MEM_MAP_REGIONS phys %#llx handle %#x\n", (unsigned long long)phys, *handle);
	return true;
}

'''
assert marker in s
s = s.replace(marker, helpers + marker, 1)

old = """\tuint8_t p[512];
\tuint32_t n = 0;
\tint st;

\ttell("adsp: gpr: graph probe: GRAPH_OPEN one I2S sink module 0x0700100A (type-only container, no data)\\n");
"""
new = """\tuint8_t p[512], *shm;
\tuint32_t n = 0, w0, handle = 0;
\tuint64_t shm_phys;
\tint st;

\ttell("adsp: gpr: graph probe: GRAPH_OPEN one I2S sink module 0x0700100A (OOB payload, no data)\\n");
\tshm = kalloc_data(4096, Z_WAITOK | Z_ZERO);
\tif (shm == NULL) {
\t\ttell("adsp: gpr: no 4K buffer for the OOB payload\\n");
\t\treturn;
\t}
\tshm_phys = (uint64_t)ml_vtophys((vm_offset_t)shm);
\tif (!gpr_map_shm(shm_phys, &handle)) {
\t\tkfree_data(shm, 4096);
\t\treturn;
\t}
"""
assert old in s
s = s.replace(old, new, 1)

old = """\tgpr_finish(p, n);
\ttell("adsp: gpr: GRAPH_OPEN packet %u bytes\\n", n);
\tst = gpr_send_cmd(p, n, 0x01001000);
\ttell("adsp: gpr: GRAPH_OPEN I2S sink -> %d (0 = accepted)\\n", st);
"""
new = """\tgpr_finish(p, n);
\ttell("adsp: gpr: GRAPH_OPEN payload %u bytes -> shared memory, packet becomes 40 bytes\\n", n - 40);
\tmemcpy(shm, p + 40, n - 40);
\t__asm__ volatile("dsb sy" ::: "memory");
\t{
\t\tuint32_t lo = (uint32_t)shm_phys, hi = (uint32_t)(shm_phys >> 32);
\t\tmemcpy(p + 24, &lo, 4);
\t\tmemcpy(p + 28, &hi, 4);
\t}
\tmemcpy(p + 32, &handle, 4);
\tn = 40;
\tw0 = (6u << 4) | (n << 8);
\tmemcpy(p, &w0, 4);
\tst = gpr_send_cmd(p, n, 0x01001000);
\ttell("adsp: gpr: GRAPH_OPEN I2S sink -> %d (0 = accepted)\\n", st);
"""
assert old in s
s = s.replace(old, new, 1)

old = """\tst = gpr_send_cmd(p, n, 0x01001013);
\ttell("adsp: gpr: CLOSE_ALL after graph probe -> %d\\n", st);
}
"""
new = """\tst = gpr_send_cmd(p, n, 0x01001013);
\ttell("adsp: gpr: CLOSE_ALL after graph probe -> %d\\n", st);
\tkfree_data(shm, 4096);
}
"""
assert old in s
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('GPR_OOB_OK')
