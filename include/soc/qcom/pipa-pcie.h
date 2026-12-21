/* SPDX-License-Identifier: GPL-2.0-only */
#ifndef __SOC_QCOM_PIPA_PCIE_H
#define __SOC_QCOM_PIPA_PCIE_H

#include <linux/types.h>

struct pci_dev;
struct pci_host_bridge;
struct phy;
struct clk_bulk_data;

#ifdef CONFIG_PIPA_PCIE_DRV
bool pipa_pcie_gate_allowed(struct pci_host_bridge *bridge);
bool pipa_pcie_phy_clocks(struct phy *phy, struct clk_bulk_data *clks);
struct clk_hw;

void pipa_pcie_handoff(struct pci_dev *pdev);
void pipa_pcie_reclaim(void);
struct clk_hw *pipa_pcie_xo_parent(void);
bool pipa_pcie_only_xo_user(struct clk_hw *xo);
u32 pipa_pcie_sleep_xo(void);
#else
static inline void pipa_pcie_handoff(struct pci_dev *pdev) {}
static inline void pipa_pcie_reclaim(void) {}
static inline u32 pipa_pcie_sleep_xo(void) { return 0; }
#endif
#endif
