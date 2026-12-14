// SPDX-License-Identifier: GPL-2.0-only
// Supervised sol bench trial before ADSP startup. No bus alias or auto-probe.
#include <linux/err.h>
#include <linux/io.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/soc/qcom/smem.h>

#define SOL_ITEM 134
#define WORDS 19
#define BYTES (WORDS * sizeof(u32))

static bool once;
module_param(once, bool, 0);
static int status;
module_param_named(result, status, int, 0444);

enum trial_result {
	REFUSED = 0, BAD_BOARD, LOOKUP_FAILED, ALLOC_FAILED, OTHER_SIZE,
	OCCUPIED, READY, VERIFY_FAILED, FILLED_EMPTY, FILLED_NEW
};

static const char * const props[] = {
	"platform", "product", "stage", "major", "minor", "variant", "modem_sku"
};

static bool read_board(u32 *board)
{
	struct device_node *np;
	unsigned int i;

	np = of_find_compatible_node(NULL, NULL, "modemsmem");
	if (!np)
		return false;
	if (!of_device_is_available(np)) {
		of_node_put(np);
		return false;
	}
	of_node_put(np);
	np = of_find_node_by_path("/chosen/plat");
	if (!np)
		return false;
	for (i = 0; i < ARRAY_SIZE(props); i++)
		if (of_property_read_variable_u32_array(np, props[i], board + i, 1, 1) != 1)
			break;
	of_node_put(np);
	return i == ARRAY_SIZE(props) && board[0] == 2 && board[1] == 11;
}

static bool matches(const u32 __iomem *record, const u32 *board)
{
	unsigned int i;

	if (readl(record) != 1)
		return false;
	for (i = 0; i < ARRAY_SIZE(props); i++)
		if (readl(record + 2 + i) != board[i])
			return false;
	return true;
}

static int publish(void)
{
	u32 board[ARRAY_SIZE(props)];
	u32 __iomem *record;
	size_t size = 0;
	bool fresh = false;
	unsigned int i;

	if (!once)
		return REFUSED;
	if (!read_board(board))
		return BAD_BOARD;
	record = qcom_smem_get(QCOM_SMEM_HOST_ANY, SOL_ITEM, &size);
	if (IS_ERR(record) && PTR_ERR(record) == -ENOENT) {
		// Never take ownership on an allocation race, even on -EEXIST.
		if (qcom_smem_alloc(QCOM_SMEM_HOST_ANY, SOL_ITEM, BYTES))
			return ALLOC_FAILED;
		fresh = true;
		record = qcom_smem_get(QCOM_SMEM_HOST_ANY, SOL_ITEM, &size);
	}
	if (IS_ERR_OR_NULL(record))
		return LOOKUP_FAILED;
	if (size != BYTES)
		return OTHER_SIZE;
	if (matches(record, board))
		return READY;
	// Even a fresh allocation can contain stale data. Refuse any nonzero word.
	for (i = 0; i < WORDS; i++)
		if (readl(record + i))
			return OCCUPIED;

	// Publish the platform gate last. Leave factory, radio and reserved fields alone.
	writel(1, record);
	for (i = 1; i < ARRAY_SIZE(props); i++)
		writel(board[i], record + 2 + i);
	writel(board[0], record + 2);
	if (!matches(record, board))
		return VERIFY_FAILED;
	return fresh ? FILLED_NEW : FILLED_EMPTY;
}

static int __init sol_trial_init(void)
{
	status = publish();
	return 0;
}

static void __exit sol_trial_exit(void) { }

module_init(sol_trial_init);
module_exit(sol_trial_exit);
MODULE_LICENSE("GPL v2");
MODULE_DESCRIPTION("Sol one-shot early board publication trial. Unload does not undo SMEM.");
