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
# Upgrading a pool imported read-only to read-write should succeed when
# cache and slog devices are present.
#
# STRATEGY:
# 1. Create a pool with a slog and a cache device
# 2. Export and import the pool read-only
# 3. Set readonly=off; verify writes succeed and log/cache remain ONLINE
#

verify_runnable "global"

log_assert "ro->rw upgrade succeeds with cache and slog devices present"
log_onexit rorw_cleanup

RORW_FS_COUNT=1
rorw_create_vdevs 1
rorw_create_pool stripe
rorw_create_filesystems

typeset log_vdev="$TEST_BASE_DIR/rorw.$$.log"
typeset cache_vdev="$TEST_BASE_DIR/rorw.$$.cache"
log_must truncate -s "$RORW_VDEV_SIZE" "$log_vdev" "$cache_vdev"
RORW_VDEVS+=("$log_vdev" "$cache_vdev")

log_must zpool add "$RORW_POOL" log "$log_vdev"
log_must zpool add "$RORW_POOL" cache "$cache_vdev"
log_must check_state "$RORW_POOL" "$log_vdev" "online"
log_must check_state "$RORW_POOL" "$cache_vdev" "online"

rorw_export_import_readonly
rorw_verify_readonly

rorw_upgrade_and_verify
log_must check_state "$RORW_POOL" "$log_vdev" "online"
log_must check_state "$RORW_POOL" "$cache_vdev" "online"

log_pass "Filesystem successfully upgraded from read-only to read/write with slog/cache"
