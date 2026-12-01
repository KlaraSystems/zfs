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
# the pool is DEGRADED.
#
# STRATEGY:
# 1. Create a mirror pool with writable filesystems and seed data
# 2. Persistently offline one side so the pool is DEGRADED
# 3. Export and import the pool read-only; verify DEGRADED + RO
# 4. Set readonly=off; verify still DEGRADED and writes succeed
#

verify_runnable "global"

log_assert "ro->rw upgrade succeeds on a DEGRADED mirror"
log_onexit rorw_cleanup
rorw_setup_mirror

typeset offline_vdev="${RORW_VDEVS[1]}"
log_must zpool offline "$RORW_POOL" "$offline_vdev"
log_must wait_for_degraded "$RORW_POOL"
log_must check_state "$RORW_POOL" "$offline_vdev" "offline"

rorw_export_import_readonly
log_must test "$(get_pool_prop health "$RORW_POOL")" == "DEGRADED"
log_must check_state "$RORW_POOL" "$offline_vdev" "offline"
rorw_verify_readonly

rorw_upgrade_and_verify
log_must test "$(get_pool_prop health "$RORW_POOL")" == "DEGRADED"
log_must check_state "$RORW_POOL" "$offline_vdev" "offline"
log_pass "Filesystem successfully upgraded from ro->rw while degraded"
