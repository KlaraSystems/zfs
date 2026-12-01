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
# an unused pool checkpoint is present, and the checkpoint must survive.
#
# STRATEGY:
# 1. Create a pool with writable filesystems and seed data
# 2. Take a pool checkpoint
# 3. Export and import the pool read-only
# 4. Set readonly=off; verify writes succeed and the checkpoint remains
#

verify_runnable "global"

log_assert "ro->rw upgrade succeeds with an unused checkpoint present"
log_onexit rorw_cleanup
rorw_setup_stripe

log_must zpool checkpoint "$RORW_POOL"
# Parsable checkpoint property is 0 with no checkpoint, non-zero when set.
log_must test "$(get_pool_prop checkpoint "$RORW_POOL")" != "0"

rorw_export_import_readonly
log_must test "$(get_pool_prop checkpoint "$RORW_POOL")" != "0"
rorw_verify_readonly

rorw_upgrade_and_verify
log_must test "$(get_pool_prop checkpoint "$RORW_POOL")" != "0"
log_pass "Filesystem successfully upgraded from read-only to read/write with checkpoint"
