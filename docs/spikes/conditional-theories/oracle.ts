// Only the strict register is production code. The challenger changes > to >=.
// Fix logical counter and replica so natural rank models the whole comparison.
import { LwwRegister } from "../../../src/kernel/lww.ts";
import { compareHlc } from "../../../src/kernel/hlc.ts";

const clock = (physical: number) => ({ physical, logical: 0, replicaId: "r" });
const domain = [0, 1, 2];
for (const k of domain) for (const p of domain) {
  for (const r of domain) for (const v of domain) {
    const reg = new LwwRegister<number>();
    reg.set(p, clock(k));
    const accepted = reg.set(v, clock(r));
    const loose = compareHlc(clock(r), clock(k)) >= 0;
    // These are machine-readable rows even when the terminal forces colors.
    const row = [k, p, r, v, reg.hlc!.physical, reg.value, +accepted,
      loose ? r : k, loose ? v : p, +loose];
    process.stdout.write(row.join(" ") + "\n");
  }
}
