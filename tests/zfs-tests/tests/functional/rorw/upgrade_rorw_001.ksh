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
# Upgrading a pool imported read-only to read-write should succeed and
# remount datasets writable.
#
# STRATEGY:
# 1. Create a pool with writable filesystems and seed data
# 2. Export and import the pool read-only
# 3. Verify reads succeed and writes fail
# 4. Set readonly=off and verify writes succeed on all filesystems
#

verify_runnable "global"

log_assert "ro import then zpool set readonly=off remounts filesystems rw"
log_onexit rorw_cleanup
rorw_setup_stripe
rorw_export_import_readonly
rorw_verify_readonly
rorw_upgrade_and_verify

log_pass "Filesystem successfully upgraded from read-only to read/write"
