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
# Copyright 2007 Sun Microsystems, Inc.  All rights reserved.
# Use is subject to license terms.
#

#
# Copyright (c) 2013, 2016 by Delphix. All rights reserved.
#

#
# Copyright (c) 2026, Klara Systems, Inc.  All rights reserved.
#

. $STF_SUITE/tests/functional/rorw/rorw.kshlib

#
# DESCRIPTION:
# Upgrading a pool imported read-only to read-write should succeed while
# device removal is in progress.
#
# STRATEGY:
# 1. Create a multi-vdev stripe pool with writable filesystems
# 2. Suspend removal progress and remove one top-level vdev
# 3. Export and import the pool read-only
# 4. Set readonly=off; verify writes succeed while removal continues
# 5. Resume removal and wait for it to complete
#

verify_runnable "global"

log_assert "ro->rw upgrade succeeds during an in-progress device removal"
log_onexit rorw_cleanup

RORW_ORIG_REMOVAL_SUSPEND=$(get_tunable REMOVAL_SUSPEND_PROGRESS)

# Two top-level vdevs so one can be removed into the other.
RORW_VDEV_SIZE=$((MINVDEVSIZE * 2))
rorw_create_vdevs 2
rorw_create_pool stripe
rorw_create_filesystems

typeset dir="$(rorw_mnt_dir 1)"
log_must dd if=/dev/urandom of="$dir/bulk" bs=1M count=8
sync_pool "$RORW_POOL"

typeset remove_vdev="${RORW_VDEVS[0]}"
log_must set_tunable32 REMOVAL_SUSPEND_PROGRESS 1
log_must zpool remove "$RORW_POOL" "$remove_vdev"
sync_pool "$RORW_POOL"
log_must is_pool_removing "$RORW_POOL"

rorw_export_import_readonly
rorw_verify_readonly

rorw_upgrade_and_verify
log_must is_pool_removing "$RORW_POOL"

log_must set_tunable32 REMOVAL_SUSPEND_PROGRESS "$RORW_ORIG_REMOVAL_SUSPEND"
RORW_ORIG_REMOVAL_SUSPEND=""
log_must zpool wait -t remove "$RORW_POOL"
sync_pool "$RORW_POOL"
log_must is_pool_removed "$RORW_POOL"
log_mustnot vdevs_in_pool "$RORW_POOL" "$remove_vdev"

log_pass "Filesystem successfully upgraded from ro to rw during device removal"
