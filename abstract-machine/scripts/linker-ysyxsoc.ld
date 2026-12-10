ENTRY(_fsbl)
# 整个系统启动从_fsbl开始, 设置为ENTRY

/*
ysyxSoC 专用链接脚本。

到这里.o和.a文件都准备就绪, 需要规定如何将他们融合成一个大.elf文件, 并且规定这个大文件的每个部分对应这个机器的的什么存储位置(LMA, VMA)
比如riscv32e-ysyxsoc的am到这一步的section有 fsbl, ssbl, 若干 text rodata data bss, 或许还有某些用户程序会自己设定的段名(比如rtt的srodata等)

1. 融合成大.elf文件
2. 指定各部分存储地址

因为在这里链接脚本里面才指定具体的物理存储地址, 所以, 用户程序以及系统程序中可以用某些.ld当中定义的 地址符号(e.g. _heap_start)
链接的时候, 该符号会有实际对应的物理地址, 再做变量替换

⭐ 存储空间有:
      flash 0x3000_0000  16MB   LMA
      sram  0x0f00_0000   8KB   栈
      sdram 0xa000_0000~0xbfff_ffff    仿真扩展后暂时有128MB  VMA: 程序本体(text/rodata/data/bss) + 堆

⭐ _pmem_start / _sram_start / _entry_offset 由 LDFLAGS 的 --defsym 传入, 见 scripts/platform/ysyxsoc.mk。

⭐ 这里的"."跟的都是VMA
*/

MEMORY {
  flash : ORIGIN = 0x30000000, LENGTH = 16M
  sram  : ORIGIN = 0x0f000000, LENGTH = 8K
  psram : ORIGIN = 0x80000000, LENGTH = 4M
  sdram : ORIGIN = 0xa0000000, LENGTH = 128M
}

# Sections, .ld文件的职责之一就是把这些sections组织起来
SECTIONS {

/* ⭐: FSBL  */
  . = _pmem_start + _entry_offset;   /* flash: 复位 PC 指的就在这里 */
  .fsbl : {
    _boot_start = .;
    KEEP(*(fsbl))      /* ⭐ 入口段必须 KEEP, 否则 --gc-sections 会把它当垃圾删掉 */
    _boot_end = .;
  } > flash AT> flash


  . = ORIGIN(sdram);

/* ⭐: SSBL  */
  .ssbl : {
    _ssbl_start = .;
    *(ssbl)
    _ssbl_end = .;
    . = ALIGN(4); 
  } > sdram AT > flash

  _ssbl_lma = LOADADDR(.ssbl);



  .text : {
    _text_start = .;
    *(.text*)
    _text_end = .;
    . = ALIGN(4); 
  } > sdram AT> flash

  _text_lma   = LOADADDR(.text);


  .rodata : {
    _rodata_start = .;
    *(.rodata*)
    *(.srodata*)               
    _rodata_end = .;
    . = ALIGN(4); 
  } > sdram AT> flash

  _rodata_lma = LOADADDR(.rodata);



  /* ⭐ 这里除了标准 C 的 .data/.sdata, 还额外收了 rt-thread-am 的几条输入段
        (FSymTab / VSymTab / .rti_fn* / UtestTcTab / __am_apps.data*)。
        它们在 rt-thread-am 的 extra.ld 里本来是靠 "INSERT 插队" 塞进来的, 但 ysyxSoC 是
        "VMA 在 SDRAM / LMA 在 flash, 靠 start.S 搬" 的方案, INSERT 插进来的段拿不到
        AT> flash(于是 LMA 落在 SDRAM, objcopy 出来的 .bin 会几个 GB), 而且 INSERT 不推进
        位置计数器, 会把 _data_end/_bss_end/_heap_start 全留在这些段前面。所以直接在这里
        收编, 让 VMA/LMA 两边同步推进、_data_end 自然盖住它们。
        编译普通 AM 程序时这些名字一个都匹配不到, 等于没写(不会有空段, 地址也不变)。

        另外 _data_start.._data_end 必须与 _data_lma 起的一段 flash 严格逐字节对应,
        且起始地址 4 字节对齐, 否则 start.S 里的 lw 搬运会非对齐陷入。 */

  .data : {
    _data_start = .;   
      
    *(.data*)
    *(.sdata*)            
    *(.sdata2*)

    /* section information for finsh shell */
    __fsymtab_start = .;
    KEEP(*(FSymTab))
    __fsymtab_end = .;
    . = ALIGN(8);
    __vsymtab_start = .;
    KEEP(*(VSymTab))
    __vsymtab_end = .;
    . = ALIGN(8);

    /* rt-thread 的自动初始化表(INIT_EXPORT), 按 .rti_fn.* 的字典序排, 所以用 SORT */
    . = ALIGN(8);
    __rt_init_start = .;
    KEEP(*(SORT(.rti_fn*)))
    __rt_init_end = .;
    . = ALIGN(8);

    __rt_utest_tc_tab_start = .;
    KEEP(*(UtestTcTab))
    __rt_utest_tc_tab_end = .;

    . = ALIGN(8);
    __am_apps_data_start = .;
    *(__am_apps.data*)
    *(__am_apps.sdata*)
    __am_apps_data_end = .;
    . = ALIGN(8);

    _data_end = .;
  } > sdram AT> flash

  edata = .;
  _data = .;

  _data_lma = LOADADDR(.data);




  .bss : {
    _bss_start = .;       /* .bss 没有初值, 由 bootloader 清零, 不参与搬运 */
    *(.bss*)
    *(.sbss*)
    *(.sbss2*)
    *(.scommon)

    /* ⭐ 同上, rt-thread-am 的 __am_apps.bss* 也直接收编进 .bss,
          这样 _bss_end 和 _heap_start 天然在它们后面(堆不会和 __am_apps.bss 重叠)。 */

    . = ALIGN(8);
    __am_apps_bss_start = .;
    *(__am_apps.bss*)
    *(__am_apps.sbss*)
    *(__am_apps.scommon*)
    __am_apps_bss_end = .;
    _bss_end = .;
  } > sdram




  _heap_start = ALIGN(4);
  _heap_end   = ORIGIN(sdram) + LENGTH(sdram);

# 定义_stack_pointer指向栈底, 用来初始化sp
  _stack_pointer = ORIGIN(sram) + LENGTH(sram);
  _stack_top     = ORIGIN(sram);

}

