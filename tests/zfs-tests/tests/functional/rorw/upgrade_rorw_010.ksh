#!/bin/ksh -p
# SPDX-License-Identifier: CDDL-1.0
#
# CDDL HEADER START
#
# The contents of this file are subject to the terms of the
# Common Development and Distribution License (the "License").
# You may not use this file except in compliance with the License.
#
# You can obtain a copy of the license at usr/src/OPENSOLARIS.LICENSE
# or https://opensource.org/licenses/CDDL-1.0.
# See the License for the specific language governing permissions
# and limitations under the License.
#
# When distributing Covered Code, include this CDDL HEADER in each
# file and include the License file at usr/src/OPENSOLARIS.LICENSE.
# If applicable, add the following below this CDDL HEADER, with the
# fields enclosed by brackets "[]" replaced with your own identifying
# information: Portions Copyright [yyyy] [name of copyright owner]
#
# CDDL HEADER END
#

#
# Copyright (c) 2026, Klara Systems, Inc.  All rights reserved.
#

. $STF_SUITE/tests/functional/rorw/rorw.kshlib

#
# DESCRIPTION:
# Upgrading a pool imported read-only to read-write should succeed while
# a resilver is in progress.
#
# STRATEGY:
# 1. Create a single-disk pool, write data, and suspend scan progress
# 2. Attach a second disk to start a resilver; verify it is in progress
# 3. Export and import the pool read-only
# 4. Set readonly=off; verify writes succeed while still resilvering
# 5. Resume the scan and wait for resilver to complete
#

verify_runnable "global"

function cleanup
{
	rorw_cleanup
}

log_assert "ro->rw upgrade succeeds during an in-progress resilver"
log_onexit cleanup

RORW_ORIG_SCAN_SUSPEND=$(get_tunable SCAN_SUSPEND_PROGRESS)

# Larger vdevs so a small bulk write leaves the attach with real work.
RORW_VDEV_SIZE=$((MINVDEVSIZE * 2))
rorw_create_vdevs 1
rorw_create_pool stripe
rorw_create_filesystems

# Give the resilver something to do.
typeset dir="$(rorw_mnt_dir 1)"
log_must dd if=/dev/urandom of="$dir/bulk" bs=1M count=16
sync_pool "$RORW_POOL"

# Unused second vdev for attach (must not already be in the pool).
typeset attach_vdev="$TEST_BASE_DIR/rorw.$$.attach"
log_must truncate -s "$RORW_VDEV_SIZE" "$attach_vdev"
RORW_VDEVS+=("$attach_vdev")

log_must set_tunable32 SCAN_SUSPEND_PROGRESS 1
log_must zpool attach "$RORW_POOL" "${RORW_VDEVS[0]}" "$attach_vdev"
log_must is_pool_resilvering "$RORW_POOL"

rorw_export_import_readonly
rorw_verify_readonly

rorw_upgrade_and_verify
log_must is_pool_resilvering "$RORW_POOL"

log_must set_tunable32 SCAN_SUSPEND_PROGRESS "$RORW_ORIG_SCAN_SUSPEND"
RORW_ORIG_SCAN_SUSPEND=""
log_must zpool wait -t resilver "$RORW_POOL"
log_must is_pool_resilvered "$RORW_POOL"

log_pass "Filesystem successfully upgraded from ro to rw during resilver"
