#include <am.h>
#include <riscv/riscv.h>
#include <klib.h>
// in src/$ISA, must implement all of the functions defined in am/include/am.h

static Context* (*user_handler)(Event, Context*) = NULL;

const char *reg_names_rv32[] = {
  "$0", "ra", "sp", "gp", "tp", "t0", "t1", "t2",
  "s0", "s1", "a0", "a1", "a2", "a3", "a4", "a5",
  "a6", "a7", "s2", "s3", "s4", "s5", "s6", "s7",
  "s8", "s9", "s10", "s11", "t3", "t4", "t5", "t6"
};

void print_context(struct Context *ctx) {
  if (ctx == NULL) {
    printf("[Context] Pointer is NULL!\n");
    return;
  }
  printf("Address of Context struct: %p\n", (void*)ctx);
  
  for (int i = 0; i < 32; i++) {
    printf("%3s: 0x%08lx  ", reg_names_rv32[i], (unsigned long)ctx->gpr[i]);
    if ((i + 1) % 4 == 0) {
      printf("\n");
    }
  }
  printf("mcause  : 0x%08lx  (Dec: %ld)\n", (unsigned long)ctx->mcause, (long)ctx->mcause);
  printf("mstatus : 0x%08lx\n", (unsigned long)ctx->mstatus);
  printf("mepc    : 0x%08lx\n", (unsigned long)ctx->mepc);
  printf("pdir    : %p\n", ctx->pdir);
}

// core exception handle function   (OS do some arrangement)
Context* __am_irq_handle(Context *c) {
  if (user_handler) {
    Event ev = {0};
    printf("%usdf\n", c->mcause);
    // !!! only deal with ev.event until now
    switch (c->mcause) {
      case 0xb: ev.event = EVENT_YIELD; break;
      default: ev.event = EVENT_ERROR; break;
    }
    print_context(c);
    c = user_handler(ev, c);   // call exception process guest call back function (Guest do some arrangement)
    assert(c != NULL);
  }

  return c;
}

extern void __am_asm_trap(void);

// Event(Context) -> specific callback function
// When an event occurs, CTE will call this callback function with the event and the associated context as arguments, 
// handing it over to the operating system for subsequent processing
bool cte_init(Context*(*handler)(Event, Context*)) {
  // initialize exception entry
  /*
  la t0, __am_asm_trap   把函数的地址加载到通用寄存器 t0 中 (对应 "r")
  csrw mtvec, t0         把 t0 的值写入控制寄存器 mtvec (对应 %0)
  */
  asm volatile("csrw mtvec, %0" : : "r"(__am_asm_trap));   //  set the exception entry address to the mtvec register, jump to __am_asm_trap

  // register event handler
  user_handler = handler;

  return true;
}

Context *kcontext(Area kstack, void (*entry)(void *), void *arg) {
  return NULL;
}

// trap operation, intentionally trigger trap (ecall)
void yield() {
#ifdef __riscv_e
  asm volatile("li a5, -1; ecall");
#else
  asm volatile("li a7, -1; ecall");
#endif
}



bool ienabled() {
  return false;
}

void iset(bool enable) {
}
