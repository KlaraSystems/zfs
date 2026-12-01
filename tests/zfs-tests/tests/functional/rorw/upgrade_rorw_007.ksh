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
# Upgrading a pool imported read-only to read-write must fail when the
# on-disk uberblock no longer matches what was loaded at import (the
# "another host wrote to the pool" / MMP-style stale-uberblock case in
# spa_make_writeable()).
#
# STRATEGY:
# 1. Create a pool and capture a snapshot of its vdev files
# 2. Advance the pool (extra write) so the live uberblock is newer
# 3. Import read-only (spa loads the newer uberblock)
# 4. Restore the older vdev images under the imported pool
# 5. Verify readonly=off fails and the pool stays read-only
#

verify_runnable "global"

typeset -a RORW_VDEV_BAKS=()

function cleanup
{
	typeset bak
	for bak in "${RORW_VDEV_BAKS[@]}"; do
		rm -f "$bak"
	done
	RORW_VDEV_BAKS=()
	rorw_cleanup
}

log_assert "readonly=off fails when on-disk uberblock diverged since RO import"
log_onexit cleanup

RORW_FS_COUNT=1
rorw_setup_stripe
sync_pool "$RORW_POOL"

# Snapshot vdevs at txg T0 (quiesced).
typeset vdev
for vdev in "${RORW_VDEVS[@]}"; do
	typeset bak="${vdev}.t0"
	log_must cp "$vdev" "$bak"
	RORW_VDEV_BAKS+=("$bak")
done

# Advance on-disk state to T1.
typeset dir="$(rorw_mnt_dir 1)"
log_must eval "echo advance-to-t1 > $dir/advance"
sync_pool "$RORW_POOL"

log_must zpool export "$RORW_POOL"
log_must zpool import -d "$TEST_BASE_DIR" -o readonly=on "$RORW_POOL"
log_must test "$(get_pool_prop readonly "$RORW_POOL")" == "on"
rorw_verify_readonly

# Simulate another host rewriting labels to an older/different uberblock
# while we still hold the RO import of T1.
for vdev in "${RORW_VDEVS[@]}"; do
	log_must dd if="${vdev}.t0" of="$vdev" bs=1M conv=notrunc
done

log_mustnot zpool set readonly=off "$RORW_POOL"
log_must test "$(get_pool_prop readonly "$RORW_POOL")" == "on"
rorw_verify_readonly

log_pass "Filesystem failed to upgrade from read-only to read/write due to uberblock mismatch"
