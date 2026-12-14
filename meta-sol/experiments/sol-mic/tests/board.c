// SPDX-License-Identifier: GPL-2.0-only
// Host simulation of the publisher. No kernel or audio device access.
#include <stdint.h>
#include <errno.h>
#include <assert.h>
#include <string.h>
typedef uint32_t u32;
#define __init
#define __exit
#define __iomem
#define module_param_named(n,v,t,m) _Static_assert((m)==0444, "read-only")
#define MODULE_PARM_DESC(a,b)
#define MODULE_LICENSE(a)
#define MODULE_DESCRIPTION(a)
#define module_init(a)
#define module_exit(a)
#define QCOM_SMEM_HOST_ANY (-1)
#define IS_ERR(p) ((uintptr_t)(p) >= (uintptr_t)-4095)
#define IS_ERR_OR_NULL(p) (!(p) || IS_ERR(p))
#define PTR_ERR(p) ((intptr_t)(p))
static u32 mock[19];
static void *value;
static size_t bytes;
static unsigned calls;
static void *qcom_smem_get(unsigned host, unsigned item, size_t *size)
{
    assert(host == (unsigned)-1 && item == 134);
    ++calls;
    *size = bytes;
    return value;
}
#include <stdbool.h>
#define ARRAY_SIZE(a) (sizeof(a)/sizeof(*(a)))
#define module_param(n,t,m) _Static_assert((m)==0, "load only")
struct device_node { int n; };
static struct device_node node;
static u32 dt[] = {2,11,4,5,6,7,8};
static bool available = true;
static int badprop = -1, fail_alloc, writes, allocs, lost;
static struct device_node *of_find_compatible_node(void *a,void *b,const char *c) {
    assert(!a && !b && !strcmp(c,"modemsmem")); return &node;
}
static bool of_device_is_available(struct device_node *d) {assert(d == &node);return available;}
static void of_node_put(struct device_node *d) {assert(d == &node);}
static struct device_node *of_find_node_by_path(const char *s) {
    assert(!strcmp(s,"/chosen/plat")); return &node;
}
static int of_property_read_variable_u32_array(struct device_node *d,const char *s,u32 *p,int lo,int hi) {
    const char *keys[] = {"platform","product","stage","major","minor","variant","modem_sku"};
    assert(d==&node && lo==1 && hi==1);
    for (int i=0;i<7;i++) if (!strcmp(s,keys[i])) {
        if (i==badprop) return -1;
        *p=dt[i]; return 1;
    }
    return -1;
}
static int qcom_smem_alloc(unsigned host,unsigned item,size_t size) {
    assert(host==(unsigned)-1 && item==134 && size==76 && value==(void *)-ENOENT);
    ++allocs;
    if (!fail_alloc) value=mock;
    return fail_alloc;
}
static u32 readl(const u32 *p) {
    assert(value==mock && bytes==76 && p>=mock && p<mock+19);
    return *p;
}
static void writel(u32 n,u32 *p) {
    assert(value==mock && bytes==76 && !*p);
    assert(p==mock || (p>=mock+2 && p<=mock+8));
    if (++writes==8) assert(p==mock+2);
    if (!lost) *p=n;
}
#include "sol_board_trial.c"
static void check(void *v,size_t size,int code,int w,int a) {
    value=v;bytes=size;calls=allocs=writes=0;
    u32 original[19]; memcpy(original,mock,sizeof(mock));
    assert(sol_trial_init()==0 && status==code && writes==w && allocs==a);
    assert(calls==(unsigned)(code<2 ? 0 : 1+!!(a && !fail_alloc)));
    sol_trial_exit();
    if (!w) assert(!memcmp(original,mock,sizeof(mock)));
    if (code==8 || code==9) {
        assert(mock[0]==1 && !memcmp(mock+2,dt,sizeof(dt)));
        assert(!mock[1]);
        for(int i=9;i<19;i++) assert(!mock[i]);
    }
}
int main(void) {
    check(mock,76,0,0,0);
    once=true;
    available=false;check(mock,76,1,0,0);available=true;
    for(badprop=0;badprop<7;badprop++) check(mock,76,1,0,0);
    badprop=-1;
    dt[0]=1;check(mock,76,1,0,0);dt[0]=2;
    dt[1]=7;check(mock,76,1,0,0);dt[1]=11;
    check(NULL,76,2,0,0);check((void *)-EIO,76,2,0,0);
    fail_alloc=-EEXIST;check((void *)-ENOENT,76,3,0,1);fail_alloc=0;
    check(mock,80,4,0,0);check(mock,75,4,0,0);
    for(int i=0;i<19;i++) {
        mock[i]=0x55;
        check(mock,76,5,0,0);check((void *)-ENOENT,76,5,0,1);
        mock[i]=0;
    }
    lost=1;check(mock,76,7,8,0);lost=0;
    check(mock,76,8,8,0);check(mock,76,6,0,0);
    memset(mock,0,sizeof(mock));
    check((void *)-ENOENT,76,9,8,1);
    return 0;
}
