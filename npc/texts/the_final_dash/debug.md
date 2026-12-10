流水线处理器波形debug方法:

## 增加difftest
现在的顺序提交说明可以增加difftest来验证

## wave 用波形debug

1. 如果是卡住了:
    把每一级的 out_valid 和 in_valid 都找出来, 看看流水线是卡在哪一级

2. 如果是difftest出错了:
    设置 wave_start 和 wave_end, 案后怀疑那个就看哪个的波形

## gdb debug

run	r	            从头运行程序。run arg1 arg2 可以传参数
start	    	    启动程序并停在 main
starti	    	    启动程序并停在执行的第一条机器指令
s                   进入循环
stepi	    si	    执行一条机器指令，遇到调用指令会进入被调用函数
n                   不进入循环
nexti	    ni	    按机器指令单步，遇到调用指令通常会跨过整个调用
c                   下一个断点
finish	    fin	    运行到选中的栈帧对应的函数返回。通常也会显示返回值(解脱)
bt                  查看函数调用栈
until       u	    继续到当前栈帧中更靠后的执行位置。停在循环回跳处时，常用它跑完循环
until 140	u 140	运行到当前这次函数调用的第 140 行，或在该栈帧返回时停下
list	    l	    查看源码。list tools.c:120 查看第 120 行附近
help	    h	    查看命令帮助，例如 help watch