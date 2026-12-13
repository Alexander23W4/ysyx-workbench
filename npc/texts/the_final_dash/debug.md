流水线处理器波形debug方法:

## 增加difftest
现在的顺序提交说明可以增加difftest来验证

## wave 用波形debug

1. 如果是卡住了:
    把每一级的 out_valid 和 in_valid 都找出来, 看看流水线是卡在哪一级

2. 如果是difftest出错了:
    设置 wave_start 和 wave_end, 案后怀疑那个就看哪个的波形

## gdb debug

help	    h	    查看命令帮助，例如 help watch

[流控]
watch	watch expr	                        表达式的值变化时停下，通常会显示旧值和新值
info watchpoints	i watchpoints	        查看已设置的观察点
break	b final_print	                    执行到函数入口附近时停
break	b tools.c:120	                    在指定源文件的行上设断点
break	b *0x30000000	                    按机器指令地址设断点，适合查启动代码
break … if …	b cpu.c:120 if i == 512	    到达这行并且条件成立才停
info breakpoints	i b	                    查看断点编号、位置、启用状态和命中信息
disable / enable	disable 3 / enable 3	暂停或恢复编号为 3 的断点
delete	d 3	                                删除编号为 3 的断点或观察点
condition	condition 3 count > 100	        给已存在的断点或观察点设置条件
dprintf	dprintf tools.c:120,"i=%d\n",i	    经过这一行就打印，通常会自动继续运行

run	r	            从头运行程序。run arg1 arg2 可以传参数
start	    	    启动程序并停在 main
starti	    	    启动程序并停在执行的第一条机器指令   (i代表instr, 所以带"i"的gdb指令的颗粒度是机器指令, 普通指令颗粒度的是C代码)
s                   进入循环
stepi	    si	    执行一条机器指令，遇到调用指令会进入被调用函数
n                   不进入循环
nexti	    ni	    按机器指令单步，遇到调用指令通常会跨过整个调用
c                   下一个断点
finish	    fin	    运行到选中的栈帧对应的函数返回。通常也会显示返回值(解脱)
until       u	    继续到当前栈帧中更靠后的执行位置。停在循环回跳处时，常用它跑完循环  
until 140	u 140	运行到当前这次函数调用的第 140 行，或在该栈帧返回时停下 

[状态查看]
__|__ 打印变量
print expr	    p expr	    计算并打印表达式，可以写 p len - count、p i == limit
print/x expr	p/x expr	十六进制，适合地址、指令、寄存器
print/z expr	p/z expr	补前导零的十六进制，适合看固定宽度的寄存器值
print/t expr	p/t expr	二进制，适合看标志位
print/d expr	p/d expr	有符号十进制
print/u expr	p/u expr	无符号十进制，适合判断一个值按无符号解释是多少
print/a expr	p/a expr	按地址打印，有符号信息时可以显示附近的符号及偏移

p arr[5]@8                  从 arr[5] 开始打印 8 个连续元素

__|__ 自动打印变量
display/x flags             每次程序停下时自动打印 flags
display/i $pc               每次停下时反汇编当前 PC 处的指令
info display                查看自动显示列表
undisplay 2                 移除编号为 2 的显示项

__|__ 打印内存值
x/数量格式单位 地址 
显示格式常用 x（十六进制）、d（十进制）、c（字符）、s（字符串）、i（指令）
读取单位 b、h、w、g 分别是 1、2、4、8 字节。GDB 的 w 固定是 4 字节

x/16bx buf	                从 buf 指向的地址开始，逐字节看 16 字节，适合查字节序
x/8hx buf	                看 8 个 16 位数，适合查半字读写
x/8wx $sp	                从栈指针开始看 8 个 32 位字
x/4gx addr	                从 addr 开始看 4 个 64 位值
x/s str	                    把 str 指向的内存读成以 \0 结尾的字符串
x/8i $pc	                从当前指令开始反汇编 8 条指令
x/4wx 0xa0000000	        查看目标地址 0xa0000000 起的 4 个 32 位字
disassemble /s final_print	混合显示函数源码和汇编
disassemble /r final_print	同时看汇编和原始指令编码

__|__ 打印运行时上下文
backtrace	bt	            看函数怎么一层层调用到当前现场
backtrace -full	bt full	    打印调用栈及各帧能取得的局部变量
frame	f 0、f 2	        切到指定栈帧。0 是最内层，1 是它的调用者
up / down	up / down	    往调用者方向或被调用者方向移动

__|__ 程序源码
list	    l	    查看源码, list tools.c:120 查看第 120 行附近