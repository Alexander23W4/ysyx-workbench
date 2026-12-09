#include <am.h>
#include "ysyxsoc.h"
#include <stdio.h>

/*
uart 已经在 trm_init() 中初始化, 这里不再定义 uart_init() 函数, 不再在 ioe_init() 中初始化
*/

/*
ysyx里面, 有键盘和串口两种输入方式, 串口的输入输出在ysyx的仿真里面本质上是终端的输入输出
ysyxsoc接入nvboard, nvboard的RX接到了ysyxsoc的uart16550的rx引脚, 所以串口读是可以用的
所以在ioe.c里面, 用__am_uart_config使能了uart

这样类似下面的用户程序 has_uart==1
据此, ioe的rx需要实现: 如果DR是0, 需要返回(char)-1, 也就是0xff, 不能阻塞.  反之有数据, 正常返回

  if (has_uart) {
    while (1) {
      char ch = io_read(AM_UART_RX).data;
      if (ch == (char)-1) break;
      printf("Got (uart): %c (%d)\n", ch, ch & 0xff);
    }
  }
*/
void __am_uart_rx(AM_UART_RX_T *uart) {

  if ((*(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 5) & 0x01) == 0) {
    uart->data = (char)0xff;
    return;
  }
  uart->data = *(volatile uint8_t *)YSYXSOC_SERIAL_ADDR;
}


// 发送到tx的API设计与putch相同
void __am_uart_tx(AM_UART_TX_T *uart){
  while (!(*(volatile uint8_t *)(YSYXSOC_SERIAL_ADDR + 5) & 0x20));  // Transmitter Holding Register Empty，发送保持寄存器为空, 为 1
  *(volatile uint8_t *)YSYXSOC_SERIAL_ADDR = uart->data;
}


