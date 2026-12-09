#include <am.h>
#include <klib-macros.h>
#include "ysyxsoc.h"

extern char _heap_start, _heap_end;   // 在linker.ld划分定义
int main(const char *args);

Area heap = RANGE(&_heap_start, &_heap_end);      // 这里正式定义 heap 堆区, 然后malloc使用
static const char mainargs[MAINARGS_MAX_LEN] = TOSTRING(MAINARGS_PLACEHOLDER);     // 运行时环境传参 defined in CFLAGS 


void init_uart(void) {
    *(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 3) = 0x80;  // LCR: DLAB = 1    line control register, 打开除数锁存访问模式

    // 写除数
    *(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 0) = 0x01;  // DLL
    *(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 1) = 0x00;  // DLM

    *(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 3) = 0x03;  // LCR: 8N1  恢复正常模式, 设置字符长度为8bit, 一位停止位(bit2=0), 无校验位(bit3=0)
    // 8N1的具体含义: 8N1 = 8 位数据位、No parity（无校验）、1 位停止位
    // 空闲(1) ─ 起始位(0) ─ D0 D1 D2 D3 D4 D5 D6 D7 ─ [校验位] ─ 停止位(1) ─ 空闲(1)
}

void putch(char ch) {
  while (!(*(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 5) & 0x20));  
  *(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 0) = ch;               
} 


// 运行时环境包括先执行的两级bootloader, 然后这里的 开始trm_init 与 结束halt
void halt(int code) {
  asm volatile("ebreak");   // 这里的code传入比如main函数的ret, 存在a0, ebreak来判断这个
  while (1);   // 防止halt函数返回, 如果ebreak没有正确执行, 程序会卡死在这里
}

void _trm_init() {
  init_uart();    // 由于这里输出到 CML 的 uart是属于 TRM (putch走的是uart), 所以在这里init, 不在 ioe_init() 初始化
  int ret = main(mainargs);
  halt(ret);
}






