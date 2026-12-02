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
# Upgrading a pool imported read-only to read-write must fail when the
# underlying pool disks are not writable.
#
# STRATEGY:
# 1. Create a pool, export, and import it read-only
# 2. Force the underlying device to be read-only
# 3. Verify readonly=off fails and the pool stays read-only
#

FILE=$TEST_BASE_DIR/vdev_file

truncate -s $MINVDEVSIZE $FILE
DEV=$(losetup -f)

function cleanup
{
	losetup -d $DEV
        destroy_pool $TESTPOOL
	rm $FILE
}

log_onexit cleanup


log_must losetup $DEV $FILE
create_pool $TESTPOOL "$DEV"

log_must zpool export $TESTPOOL
log_must losetup -d $DEV
log_must losetup -r $DEV $FILE
log_must zpool import -o readonly=on $TESTPOL
log_mustnot zpool set readonly=off $TESTPOOL


log_pass "Filesystem with unwriteable disks failed upgrade from ro to rw"
