/* Private opt-in native fixture API. No public Blood WindowHost/Runner change. */
#ifndef VEIN_CPU_LOCAL_HOST_H
#define VEIN_CPU_LOCAL_HOST_H
#include "cpu_local_authority.h"
#include "ui_abi.h"
uint64_t blood_mac_cpu_local_open(uint64_t w,uint64_t h,const uint8_t *title,uint64_t title_len,uint64_t fixture_window);
uint64_t blood_mac_cpu_local_present(uint64_t host,CpuLocalStamp stamp,uint64_t observation,
    const QuadInst *quads,uint64_t quad_count,const TextRun *runs,uint64_t run_count,
    const uint8_t *text,uint64_t text_len,CpuLocalFrame *accepted);
uint64_t blood_mac_cpu_local_register_key(uint64_t host,const void *fixture_event);
uint64_t blood_mac_cpu_local_take(uint64_t host,const CpuLocalFrame *live);
#endif
