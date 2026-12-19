/* SPDX-License-Identifier: GPL-2.0-only */
#ifndef _SOC_QCOM_PIPA_POWERHAL_H
#define _SOC_QCOM_PIPA_POWERHAL_H

#include <linux/file.h>
#include <linux/fs.h>
#include <linux/mm.h>
#include <linux/of.h>

#define PIPA_GPU_LAUNCH_MS	1200
#define PIPA_GPU_TOUCH_MS	350

#if IS_ENABLED(CONFIG_PIPA_POWERHAL_CPUFREQ)
unsigned int pipa_gpu_floor(unsigned int idle_level, bool render_timer);
#endif

static inline bool pipa_powerhal_writer(void)
{
	struct name_snapshot snapshot;
	struct file *exe;
	bool match;

	if (!of_machine_is_compatible("xiaomi,pipa"))
		return false;

	exe = get_task_exe_file(current);
	if (!exe)
		return false;

	take_dentry_name_snapshot(&snapshot, exe->f_path.dentry);
	match = !strcmp(snapshot.name.name, "android.hardware.power-service.lineage-libperfmgr");
	release_dentry_name_snapshot(&snapshot);
	fput(exe);

	return match;
}

#endif
