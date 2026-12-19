// SPDX-License-Identifier: GPL-2.0-only
/* Xiaomi Pad 6 (pipa) Lineage libperfmgr CPU minimum frequency votes. */
#include <linux/cpufreq.h>
#include <linux/mutex.h>
#include <linux/timekeeping.h>
#include <soc/qcom/pipa-powerhal.h>

#include "pipa-powerhal.h"

#define PIPA_INTERACTION_KHZ	1612800
#define PIPA_MAX_REQUEST_KHZ	9999999

/*
 * Start GPU boost windows only on the corresponding little-cluster vote.
 * A repeated level-0 GPU write from composition must never renew them.
 * KGSL reads these without taking vote_lock under the device mutex.
 */
static u64 launch_until_ns;
static u64 touch_until_ns;

static void update_gpu_windows(unsigned long val)
{
	u64 now = ktime_get_boottime_ns();

	WRITE_ONCE(launch_until_ns, val == PIPA_MAX_REQUEST_KHZ ?
		   now + PIPA_GPU_LAUNCH_MS * NSEC_PER_MSEC : 0);
	WRITE_ONCE(touch_until_ns, val == PIPA_INTERACTION_KHZ ?
		   now + PIPA_GPU_TOUCH_MS * NSEC_PER_MSEC : 0);
}

/* Called only for a level-0 vote from libperfmgr. */
unsigned int pipa_gpu_floor(unsigned int idle_level, bool render_timer)
{
	u64 launch = READ_ONCE(launch_until_ns);
	u64 touch = READ_ONCE(touch_until_ns);
	u64 now = ktime_get_boottime_ns();

	/* FIXED_PERFORMANCE keeps the max CPU vote without the render timer. */
	if (launch && (!render_timer || now < launch))
		return 0;
	if (now < touch)
		return min(1U, idle_level);

	return idle_level;
}
EXPORT_SYMBOL_GPL(pipa_gpu_floor);

/*
 * INTERACTION and EXPENSIVE_RENDERING share the same big/prime votes.
 * Only INTERACTION also requests 1612800 kHz on the little cluster.
 * libperfmgr coalesces identical votes, so the little write may be the
 * only notification of a touch starting or ending during composition.
 */
static struct {
	unsigned int cpu;
	unsigned int khz;
	struct freq_qos_request *shared;
} floors[] = {
	{ .cpu = 4, .khz = 1574400 },
	{ .cpu = 7, .khz = 1747200 },
};

static bool interacting;
static DEFINE_MUTEX(vote_lock);

/* Serialize sysfs votes and detach requests before policy destruction. */
static void set_interaction(bool active)
{
	int i;

	if (interacting == active)
		return;

	interacting = active;
	for (i = 0; i < ARRAY_SIZE(floors); i++) {
		unsigned int khz = active ? floors[i].khz : FREQ_QOS_MIN_DEFAULT_VALUE;

		if (floors[i].shared)
			freq_qos_update_request(floors[i].shared, khz);
	}
}

int pipa_update_min_freq(struct cpufreq_policy *policy, unsigned long val)
{
	struct freq_qos_request *req = policy->min_freq_req;
	unsigned int cpu = cpumask_first(policy->related_cpus);
	int i, ret;

	if (!of_machine_is_compatible("xiaomi,pipa"))
		return freq_qos_update_request(req, val);

	guard(mutex)(&vote_lock);
	if (cpu == 0) {
		ret = freq_qos_update_request(req, val);
		if (ret >= 0) {
			if (!pipa_powerhal_writer())
				val = 0;
			update_gpu_windows(val);
			set_interaction(val == PIPA_INTERACTION_KHZ);
		}
		return ret;
	}

	for (i = 0; i < ARRAY_SIZE(floors); i++) {
		bool shared;

		if (cpu != floors[i].cpu)
			continue;

		shared = val == floors[i].khz && pipa_powerhal_writer();
		ret = freq_qos_update_request(req, shared && !interacting ?
					      FREQ_QOS_MIN_DEFAULT_VALUE : val);
		/* A new writer, launch or camera boost supersedes the shared vote. */
		if (ret >= 0)
			floors[i].shared = shared ? req : NULL;
		return ret;
	}

	return freq_qos_update_request(req, val);
}

void pipa_forget_min_freq(struct cpufreq_policy *policy)
{
	int i;

	guard(mutex)(&vote_lock);
	if (cpumask_test_cpu(0, policy->related_cpus)) {
		update_gpu_windows(0);
		set_interaction(false);
	}
	for (i = 0; i < ARRAY_SIZE(floors); i++) {
		if (floors[i].shared == policy->min_freq_req)
			floors[i].shared = NULL;
	}
}
