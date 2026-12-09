#include "../../include/_All.h"

/*
ysyxSoC 的 MROM 内容 + 装载逻辑

*/

uint8_t mrom[MROM_SIZE];

void load_mrom(const char *path) {
    if (path == NULL) {
        printf("[MROM] no image given, MROM stays empty\n");
        return;
    }

    FILE *fp = fopen(path, "rb");
    if (fp == NULL) {
        printf("[MROM] cannot open image: %s\n", path);
        assert(0);
    }

    fseek(fp, 0, SEEK_END);
    long size = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    if (size > (long)MROM_SIZE) {
        printf("[MROM] warning: image is %ld byte(s), larger than 4KB MROM, truncated\n", size);
    }

    size_t n = fread(mrom, 1, MROM_SIZE, fp);
    fclose(fp);
    printf("[MROM] loaded %zu byte(s) from %s\n", n, path);
}

// 返回 addr 所在的"对齐字"(小端). 和 SoC 里真正的 SRAM(AXI4RAM -> Memory[addr[12:2]]) 保持
// 一致: 两者都只给对齐字, 窄访问该取哪几个字节由 CPU 自己按 addr[1:0] 去抽.
extern "C" void mrom_read(int32_t addr, int32_t *data) {
    uint32_t off = ((uint32_t)addr - (uint32_t)MROM_BASE) & ~3u;
    if (off + 4 <= MROM_SIZE) {
        memcpy(data, &mrom[off], 4);
    } else {
        *data = 0;   // 越界读(比如 _bss 之外)返回 0, 不要回 ebreak, 否则会掩盖真正的错误
    }
}

