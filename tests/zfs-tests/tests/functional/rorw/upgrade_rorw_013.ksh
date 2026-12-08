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
# Upgrading a pool from read-only to read-write should succeed with an
# active NFS mount of a dataset held open across the upgrade.
#
# STRATEGY:
# 1. Create a pool, enable sharenfs, and mount the share locally over NFS
# 2. Set readonly=on; verify the NFS mount becomes read-only
# 3. Set readonly=off while the NFS mount is still active
# 4. Verify writes succeed over the NFS mount
#
# Note: export/import is avoided here. An NFS client mount of a local ZFS
# dataset (plus nfsd) leaves the dataset busy, so zpool export fails even
# after umount + sharenfs=off. In-session readonly on/off is the path that
# keeps the NFS mount alive across the upgrade — the case this test wants.
#

verify_runnable "global"

is_linux || log_unsupported "NFS local mount only implemented for Linux"
check_nfs
setup_nfs_server

typeset nfs_mnt="$TEST_BASE_DIR/rorw_nfs_mnt.$$"
typeset nfs_mounted=0
typeset shared_fs=""

function cleanup
{
	if ((nfs_mounted)); then
		umount -f "$nfs_mnt" || true
		nfs_mounted=0
	fi
	rmdir "$nfs_mnt" 2>/dev/null

	if [[ -n $shared_fs ]] && datasetexists "$shared_fs"; then
		zfs set sharenfs=off "$shared_fs" || true
		zfs unshare "$shared_fs" 2>/dev/null
	fi
	zpool sync $RORW_POOL
	rorw_cleanup
}

log_assert "ro->rw upgrade succeeds with an active NFS mount"
log_onexit cleanup

RORW_FS_COUNT=1
rorw_setup_stripe

shared_fs="$(rorw_fs_name 1)"
typeset local_mnt="$(rorw_mnt_dir 1)"

log_must zfs set sharenfs=on "$shared_fs"
log_must is_shared "$shared_fs"

log_must chmod -R go+w "$local_mnt"
log_must mkdir -p "$nfs_mnt"
if ! mount -t nfs -o vers=3,soft,timeo=30 "127.0.0.1:$local_mnt" \
    "$nfs_mnt"; then
	log_unsupported "NFS client mount unavailable"
fi
nfs_mounted=1

log_must test "$(cat "$nfs_mnt/$RORW_TESTFILE")" == "$RORW_CONTENT_RO"

# Convert the live pool to RO with the NFS mount still held.
log_must zpool set readonly=on "$RORW_POOL"
log_must test "$(get_pool_prop readonly "$RORW_POOL")" == "on"
log_must test "$(cat "$nfs_mnt/$RORW_TESTFILE")" == "$RORW_CONTENT_RO"
log_mustnot eval "echo should-fail > $nfs_mnt/$RORW_TESTFILE.new"

# Upgrade back to RW without dropping the NFS mount.
log_must zpool set readonly=off "$RORW_POOL"
log_must test "$(get_pool_prop readonly "$RORW_POOL")" == "off"
log_must test "$(get_prop readonly "$shared_fs")" == "off"
log_must is_shared "$shared_fs"

log_must eval "echo $RORW_CONTENT_RW > $nfs_mnt/$RORW_TESTFILE"
log_must test "$(cat "$nfs_mnt/$RORW_TESTFILE")" == "$RORW_CONTENT_RW"
log_must eval "echo $RORW_CONTENT_RW > $local_mnt/local-after-upgrade"
log_must test "$(cat "$local_mnt/local-after-upgrade")" == "$RORW_CONTENT_RW"

log_must umount -f "$nfs_mnt"
nfs_mounted=0
log_must zfs set sharenfs=off "$shared_fs"
shared_fs=""

log_pass "Filesystem successfully upgraded from ro to rw while NFS mounted"
