#include <am.h>
#include <klib.h>
#include <rtthread.h>

/*
-> Build stack for each process, init their registers (GPR CSR) as context (mepc --> code, sp, a0)
-> Process switch program for OS (the call back funcion of ecall), push & pull, switch
*/

/*
对于rtt的切换进程
可以先设置ev_handler配置如何处理EVENT_YIELD也就是ecall
然后__am_cte_init()  [调用cte_init]
再创建几个进程rt_hw_stack_init(), 每个进程都有一个Context*句柄  [调用kcontext]
然后在不同的进程里面插入 rt_hw_context_switch_to() 和 rt_hw_context_switch() 然后 yield()就ok了
*/

#define STACK_SIZE 4096

Context* next;
// rt_hw_context_switch(from, to) 里的 from 是指向当前线程 sp 槽的指针。
// yield 之后要把 trap 保存的现场写回这个槽, 否则调度器还是用旧的 thread->sp 恢复。
static void **saved_sp_slot = NULL;

// trap.S (__am_asm_trap) ->  __am_irq_handle -> ev_handler
static Context* ev_handler(Event e, Context *c) {
  switch (e.event) {
    case EVENT_YIELD:    // event is ISA indenpendent
      if (saved_sp_slot != NULL) {
        *saved_sp_slot = c;      // 把当前线程的现场写回它自己的 sp 槽
        saved_sp_slot = NULL;
      }
      return next;               // 切到目标线程的现场

    case EVENT_IRQ_TIMER: 
      break;

    default:
      rt_kprintf("Unhandled event=%d mcause=0x%08x mepc=0x%08x ra=0x%08x\n",
                e.event, (unsigned)c->mcause, (unsigned)c->mepc,
                (unsigned)c->gpr[1]);
      for (;;) {}
    }
  return c;
}

void __am_cte_init() {
  cte_init(ev_handler);
}





void rt_hw_context_switch_to(rt_ubase_t to) {
  saved_sp_slot = NULL;          // 首次切入, 没有需要保存的旧现场
  next = *(Context**)to;
  // printf("yield1\n");
  yield();
}

// from 是 &thread->sp, trap 现场要写回这里 
// 先用saved_sp_slot指针指向from(用户程序存的旧进程的Context**), Context**不会变
// 但是Context*是会随着每一次系统调用, trap重新在保存之后, 这个地址(栈上)就会变化
//   (因为进程自己要用栈的, 每次调用栈顶(sp)都会变, trap把Context存到栈顶)
// 这样event_handler就能够将新保存的Context*给到对应进程的Context**二级指针
void rt_hw_context_switch(rt_ubase_t from, rt_ubase_t to) {
  saved_sp_slot = (void**)from;  
  next = *(Context**)to;
  // printf("yield2\n");
  yield();
}

void rt_hw_context_switch_interrupt(void *context, rt_ubase_t from, rt_ubase_t to, struct rt_thread *to_thread) {
  assert(0);
}




// parameter for wrapper function
typedef struct {
  void (*tentry)(void*);
  void *parameter;
  void (*texit)(void);
} Wrapper_args;

// wrapper function, purpose: wrap texit into guest program, if function "tentry" end unexpectedly, run texit to transfer context
static void wrapper(void *arg) {
  Wrapper_args *args = (Wrapper_args*)arg;
  
  args->tentry(args->parameter);
  args->texit();

  assert(0);
}

void (*wrapper_ptr)(void*) = wrapper;   // create a pointer to wrapper function



/*
这个函数用来开一个新线程, 直接占用栈底的一块地方存 wrapper 函数的参数

这样可以在用户程序中获取当前的栈顶地址
uintptr_t sp_now;
asm volatile ("mv %0, sp" : "=r"(sp_now)); 
*/
rt_uint8_t *rt_hw_stack_init(void *tentry, void *parameter, rt_uint8_t *stack_addr, void *texit) {
  // Align
  uintptr_t stack_bottom = (uintptr_t)stack_addr;
  stack_bottom -= stack_bottom % sizeof(uintptr_t);  

  // Store wrapper_args in stack
  Wrapper_args* wagr = (Wrapper_args*)(stack_bottom - sizeof(Wrapper_args));
  wagr->parameter = parameter;
  wagr->tentry = tentry;
  wagr->texit = texit;

  // Align again
  stack_bottom  = ((uintptr_t)wagr) - (stack_bottom % sizeof(uintptr_t)); 

  // 这里为每个进程额外开辟STACK_SIZE大小的栈
  Context* context = kcontext((Area) {(void*)(stack_bottom - STACK_SIZE), (void*)stack_bottom}, (void*)wrapper_ptr, (void*)wagr);
  return (rt_uint8_t*)context;
}




