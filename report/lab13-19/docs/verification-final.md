# Lab13–Lab19 TLB 与 Cache 最终验收报告

- **更新日期：** 2026-11-19
- **分支：** `lab13-lab19`
- **验收结论：** Lab13、Lab14 n1–n6、Lab16–Lab19 的所列功能和回归均有通过证据。当前 Lab19 综合通过；hold 时序、板级 I/O 约束和布局布线尚未闭合，因此不构成 FPGA 板级时序签核。

## 验收证据

| 项目 | 结果 | 主要证据 |
| --- | --- | --- |
| Lab13 TLB | 官方写入/读回 16/16；双端口查找 26 项；定向检查 9 项通过 | [官方结果](../../../results/lab13-lab19/lab13/lab13-tlb-official-unit-20261118-01/result.txt)、[定向结果](../../../results/lab13-lab19/lab13/lab13-tlb-directed-20261118-04/result.txt) |
| Lab14 CP0/TLB | n1–n6 6/6；地址翻译 11 项通过 | [官方结果](../../../results/lab13-lab19/lab14/lab14-n1-n6-official-20261118-05/result.txt)、[翻译结果](../../../results/lab13-lab19/lab14/lab14-translate-directed-20261118-02/result.txt) |
| Lab11 参考回归 | Golden trace 94/94，共 111,625 行 | [结果](../../../results/lab13-lab19/lab14/lab11-cpu-golden-20261118-03/result.txt) |
| Lab16 Cache | 官方索引 256/256；定向检查 20 项通过 | [官方结果](../../../results/lab13-lab19/lab16/lab16-official-20261118-05/result.txt)、[定向结果](../../../results/lab13-lab19/lab16/lab16-directed-20261118-02/result.txt) |
| Lab17 ICache | 功能 94/94；bridge/cache 及 AXI fault 定向检查通过 | [功能结果](../../../results/lab13-lab19/lab17/r2l17func01/result.txt)、[fault 结果](../../../results/lab13-lab19/lab17/r2l17fault06/result.txt) |
| Lab18 DCache | 功能 94/94；DCache、仲裁、fault 与提交回归通过；3,752 次 Store 和 95 次外设写均完成 | [功能结果](../../../results/lab13-lab19/lab18/r2l18func01/result.txt)、[fault 结果](../../../results/lab13-lab19/lab18/r2l18fault05/result.txt) |
| Lab19 `func_all94` | 94/94；Store 3,752/3,752；外设写 95/95；重复 Store 为 0 | [r3l19-all94-04](../../../results/lab13-lab19/lab19/r3l19-all94-04/result.txt) |
| 软件 TLBWI | `mtc0` 设置 CP0 后执行 `tlbwi` 一次；VA `00400100` 映射至 PA `00000100`，目标指令正常写回 | [结果](../../../results/lab13-lab19/lab19/r3l19-tlbwi-e2e-01/result.txt) |
| TLB 旧响应重放 | 旧 PA 响应被丢弃，同一 VA 按新 PFN 重取；这是独立 force-event 交叉检查 | [结果](../../../results/lab13-lab19/lab19/r3l19-tlbreplay-01/result.txt) |
| Lab19 CACHE 指令 | 7/7；Store 28/28；ICache hit/miss/refill 为 397/51/51，DCache miss/writeback 为 4/2 | [结果](../../../results/lab13-lab19/lab19/r3l19-cache-01/result.txt) |
| CACHE 维护 | 10/10；包含多 Way、未映射 Index 操作及 B 等待检查 | [结果](../../../results/lab13-lab19/lab19/r3l19-maint-01/result.txt) |
| Index/Hit 契约 | 支持范围内检查通过；未映射 Hit 保持 `UNSUPPORTED_BY_SCOPE` | [结果](../../../results/lab13-lab19/lab19/r3l19-index-02/result.txt) |
| DCache 四路写回 | 四路 32 个 WDATA 全匹配；4 AW/4 B；B 返回前不报告完成 | [结果](../../../results/lab13-lab19/lab19/r3l19-wb-02/result.txt) |
| IF redirect | 7 项通过，包含 delay slot、旧响应丢弃和异常优先级 | [结果](../../../results/lab13-lab19/lab19/r3l19-redirect-01/result.txt) |
| Dhrystone / CoreMark | 两项程序输出均通过 | [Dhrystone](../../../results/lab13-lab19/lab19/r3l19-dhrystone-01/result.txt)、[CoreMark](../../../results/lab13-lab19/lab19/r3l19-coremark-01/result.txt) |
| 当前 Lab19 综合 | `synth_design` PASS；Vivado 总日志错误 0；Common 路径诊断 0 | [综合结果](../../../results/lab13-lab19/lab19/r3l19-synthesis-05/result.txt)、[综合摘要](../../../results/lab13-lab19/lab19/r3l19-synthesis-05/synthesis-summary.txt) |

## 覆盖范围说明

- `func_all94` 的访问映射走不可缓存路径：ICache hit/miss/refill 为 0，DCache hit/miss/writeback 为 0。它证明 CPU 功能和事务完成；Cache 路径由上表的 Lab19 CACHE 与定向回归覆盖。
- 软件 TLBWI 提交测试与旧 IF 响应重放测试分别通过，不能合并声称为同一场景。当前 AXI RAM 模型在软件 TLBWI 提交沿未接受旧取指的 AR 请求；重放行为由独立 force-event 用例验证。
- Lab15 的精确 TLBL/TLBS/Modified 异常不属于本轮实现范围，本报告不将其列为通过项。

## 性能结果

| 程序 | 周期 / retired | ICache hit/miss/refill | DCache hit/miss/writeback/uncache | AXI AR/R/AW/W/B | 程序标志 |
| --- | ---: | ---: | ---: | ---: | --- |
| Dhrystone | 251,834 / 51,073 | 40,789 / 133 / 133 | 6,579 / 13 / 0 / 4,559 | 12,675 / 13,697 / 2,185 / 2,185 / 2,185 | `num_data=0003343c` |
| CoreMark | 2,305,331 / 416,073 | 260,271 / 508 / 508 | 77,338 / 70 / 0 / 7,507 | 162,251 / 166,297 / 1,130 / 1,130 / 1,130 | `num_data=01394d3c` |

仿真 CPU 时钟为 100 MHz；固件吞吐输出按 50 MHz 配置计算。没有同配置的 Lab19 无 Cache 基线，因此不据此宣称 Lab19 性能加速。

## 综合与时序边界

`r3l19-synthesis-05` 使用 Vivado 2025.2、器件 `xc7a200tfbg676-2` 完成综合。RAM IP 使用相对 COE 引用；最终 Vivado 日志无错误及 Common 路径诊断。

| 资源 | 使用量 | 容量 | 利用率 |
| --- | ---: | ---: | ---: |
| LUT | 34,400 | 134,600 | 25.56% |
| LUT as memory | 10,582 | 46,200 | 22.90% |
| Registers | 11,546 | 269,200 | 4.29% |
| BRAM tiles | 256 | 365 | 70.14% |
| DSP | 0 | 740 | 0% |
| IOB | 55 | 400 | 13.75% |

- Setup WNS/TNS：`+4.235 ns / 0 ns`；setup 失败端点 0。
- Hold WHS/THS：`-0.087 ns / -5.338 ns`；hold 失败端点 66。
- 综合 warning 131、critical warning 0、synthesis error 0。
- 板级 XDC 缺失；15 个输入和 39 个输出未约束外部时序；未运行 place/route。状态为 `TIMING_NOT_CLOSED`。

## 可追溯数据

- [证据索引](../data/evidence_index.csv)
- [事务指标](../data/transaction-metrics.csv)
- 各 Run 目录保存对应源码、输入镜像清单和源完整性记录。
- 回归脚本检查：Python 单元测试 19/19 通过；`compileall` 和两个 PowerShell 验证脚本的语法解析通过。
