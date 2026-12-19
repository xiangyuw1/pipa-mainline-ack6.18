/* SPDX-License-Identifier: GPL-2.0-only */
#ifndef _CPUFREQ_PIPA_POWERHAL_H
#define _CPUFREQ_PIPA_POWERHAL_H

struct cpufreq_policy;

int pipa_update_min_freq(struct cpufreq_policy *policy, unsigned long val);
void pipa_forget_min_freq(struct cpufreq_policy *policy);

#endif
