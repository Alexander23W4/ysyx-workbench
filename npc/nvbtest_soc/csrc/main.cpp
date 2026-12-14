// ysyxSoC + NVBoard 的仿真主程序
// 把程序烧进仿真flash, 每个时钟周期 update一次NVBoard, 翻转时钟。

#include <nvboard.h>
#include <verilated.h>
#include "svdpi.h"

#include "VysyxSoCFull.h"

#include <cstdio>
#include <cstdlib>
#include <cassert>
#include <chrono>

// csrc/mem.cpp 提供 (DPI-C)
void load_flash(const char *path);

// build/auto_bind.cpp 由 constr/top.nxdc 生成
void nvboard_bind_all_pins(VysyxSoCFull *top);

// 顶层对象必须是长期存在的: NVBoard 会记住各个信号的地址, 每周期直接读写
static VysyxSoCFull dut;

static void single_cycle() {
  dut.clock = 0;
  dut.eval();
  dut.clock = 1;
  dut.eval();
}

static void do_reset(int n) {
  dut.reset = 1;
  while (n-- > 0) single_cycle();
  dut.reset = 0;
}

int main(int argc, char **argv) {
  Verilated::commandArgs(argc, argv);

  if (argc < 2) {
    printf("[NVTEST_SOC: main.cpp] lack bin file.\n");
    return 1;
  }

  load_flash(argv[1]);

  svScope cpu_scope = svGetScopeFromName("TOP.ysyxSoCFull.asic.cpu.cpu");
  assert(cpu_scope != NULL);
  svSetScope(cpu_scope);

  nvboard_bind_all_pins(&dut);   // 按 constr/top.nxdc 把引脚接上
  nvboard_init();

  do_reset(20);

  using HostClock = std::chrono::steady_clock;
  unsigned long long sim_cycles = 0;
  auto next_progress = HostClock::now();

  while (!Verilated::gotFinish()) {
    nvboard_update();
    single_cycle();

    ++sim_cycles;
    // if (sim_cycles % 1000000ULL == 0) {
    //   const auto now = HostClock::now();
    //   if (now >= next_progress) {
    //     int gprs[16] = {};
    //     int pc = 0;
    //     dut.difftest_read_gpr(gprs, &pc);

    //     std::printf("[DIAG] cycle=%llu pc=%08x a0=%08x a1=%08x a2=%u\n",
    //                 sim_cycles, static_cast<unsigned>(pc),
    //                 static_cast<unsigned>(gprs[10]),
    //                 static_cast<unsigned>(gprs[11]),
    //                 static_cast<unsigned>(gprs[12]));
    //     std::fflush(stdout);

    //     next_progress = now + std::chrono::seconds(60);
    //   }
    // }

    int endprog = 0;
    dut.check_halt(&endprog);
    if (endprog) {
      int gprs[16] = {0}, pc = 0;
      dut.difftest_read_gpr(gprs, &pc);

      if (gprs[10] == 0) printf("HIT GOOD TRAP\n");
      else               printf("HIT BAD TRAP pc=%08x a0=%08x\n", pc, gprs[10]);
      break;
    }
  }

  dut.final();
  return 0;
}
