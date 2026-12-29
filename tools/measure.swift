// swift measure.swift SECONDS   CPU, energy, GPU time and wake-ups of Vinterdal and its WebKit helpers.
import Foundation
func sh(_ c: String) -> String { let p = Process(), o = Pipe(); p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", c]; p.standardOutput = o; try! p.run(); let d = o.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); return String(decoding: d, as: UTF8.self) }
let app = Int32(sh("pgrep -x Vinterdal").trimmingCharacters(in: .whitespacesAndNewlines))!
// WebKit helpers carry the app as their responsible process
let find = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid")!
let owner = unsafeBitCast(find, to: (@convention(c) (Int32) -> Int32).self)
let pids = sh("ps -Axo pid=").split(whereSeparator: \.isWhitespace).compactMap { Int32($0) }.filter { $0 == app || owner($0) == app }
func use(_ p: Int32) -> rusage_info_v6 { var r = rusage_info_v6(); _ = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(p, RUSAGE_INFO_V6, $0) } }; return r }
func gpu() -> [Int32: Double] {
  var out: [Int32: Double] = [:], who: Int32 = 0
  for l in sh("ioreg -c AGXDeviceUserClient -r -l -w0").split(separator: "\n") {
    if let r = l.range(of: "\"IOUserClientCreator\" = \"pid ") { who = Int32(l[r.upperBound...].prefix { $0.isNumber }) ?? 0 }
    if l.contains("accumulatedGPUTime") { for part in l.components(separatedBy: "\"accumulatedGPUTime\"=").dropFirst() { out[who, default: 0] += Double(part.prefix { $0.isNumber }) ?? 0 } }
  }
  return out
}
var tb = mach_timebase_info(); mach_timebase_info(&tb); let ns = Double(tb.numer) / Double(tb.denom)
let s = Double(CommandLine.arguments.dropFirst().first ?? "20")!, t0 = Date(), a = pids.map(use), g0 = gpu(); Thread.sleep(forTimeInterval: s)
let b = pids.map(use), g1 = gpu(), dt = Date().timeIntervalSince(t0); var sum = (0.0, 0.0, 0.0, 0.0)
for (i, p) in pids.enumerated() {
  let c = Double(b[i].ri_user_time + b[i].ri_system_time - a[i].ri_user_time - a[i].ri_system_time) * ns / 1e9 / dt * 100
  let e = Double(b[i].ri_energy_nj &- a[i].ri_energy_nj) / 1e6 / dt, w = Double(b[i].ri_interrupt_wkups + b[i].ri_pkg_idle_wkups - a[i].ri_interrupt_wkups - a[i].ri_pkg_idle_wkups) / dt, g = ((g1[p] ?? 0) - (g0[p] ?? 0)) / 1e9 / dt * 100
  sum = (sum.0 + c, sum.1 + e, sum.2 + w, sum.3 + g); if c > 0.05 { print(String(format: "  %6d cpu %5.1f%%  energy %6.1f mW  wakes %5.0f/s  gpu %4.1f%%  mem %.0f MB", p, c, e, w, g, Double(b[i].ri_phys_footprint) / 1e6)) }
}
let ws = Int32(sh("pgrep -x WindowServer").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
print(String(format: "TOTAL cpu %.1f%%  cpu-energy %.0f mW  wakes %.0f/s  gpu %.1f%%  | WindowServer gpu %.1f%%", sum.0, sum.1, sum.2, sum.3, ((g1[ws] ?? 0) - (g0[ws] ?? 0)) / 1e9 / dt * 100))
