#!/bin/ksh -p
# SPDX-License-Identifier: CDDL-1.0
#
# CDDL HEADER START
#
# This file and its contents are supplied under the terms of the
# Common Development and Distribution License ("CDDL"), version 1.0.
# You may only use this file in accordance with the terms of version
# 1.0 of the CDDL.
#
# A full copy of the text of the CDDL should have accompanied this
# source.  A copy of the CDDL is also available via the Internet at
# http://www.illumos.org/license/CDDL.
#
# CDDL HEADER END
#

#
# Copyright (c) 2026, Klara Systems, Inc.  All rights reserved.
#

#
# DESCRIPTION:
# Upgrading a read-only mounted filesystem to read/write should fail
# when already imported by another system.
#
# STRATEGY:
#	 1. Simulate an active pool on another host with ztest.
#	 2. Verify 'zpool set' cannot make the pool writeable.
#

. $STF_SUITE/include/libtest.shlib
. $STF_SUITE/tests/functional/mmp/mmp.cfg
. $STF_SUITE/tests/functional/mmp/mmp.kshlib

verify_runnable "both"

function cleanup
{
	zpool export $MMP_POOL
	mmp_pool_destroy $MMP_POOL $MMP_DIR
	log_must mmp_clear_hostid
	ZTESTPID=$(pgrep ztest)
	if [ -n "$ZTESTPID" ]; then
		for pid in $ZTESTPID; do
			log_must kill -9 $pid
		done
	else
		# if ztest not running and log present, ztest crashed
		if [ -f $MMP_ZTEST_LOG ]; then
			log_note "ztest appears to have crashed.  Tail of log:"
			tail -n 50 $MMP_ZTEST_LOG
		fi
	fi
}

log_assert "multihost=on|off active pool activity checks"
log_onexit cleanup

# 1. Simulate an active pool on another host with ztest.
mmp_pool_destroy $MMP_POOL $MMP_DIR
mmp_pool_create_simple $MMP_POOL $MMP_DIR
log_must mv $MMP_CACHE ${MMP_CACHE}.stale
log_must zpool export $MMP_POOL
log_must mmp_clear_hostid
log_must mmp_set_hostid $HOSTID2
log_must zpool import -d $MMP_DIR -o readonly=on $MMP_POOL
log_note "Starting ztest in the background as hostid $HOSTID1"
opts="-VVVVV -T120 -M -k0 -f $MMP_DIR -E -p $MMP_POOL"
log_must eval "ZFS_HOSTID=$HOSTID1 ztest $opts >$MMP_ZTEST_LOG 2>&1 &"
sleep 5
while ! pgrep ztest; do
        log_must sleep 5
done

# 2. Verify 'zpool set readonly=off $MMP_POOL' cannot make the pool writeable.
MMP_IMPORTED_MSG="cannot set property for '$MMP_POOL': pool I/O is currently suspended"

log_must try_pool_command set $MMP_POOL "readonly=off" "$MMP_IMPORTED_MSG"
log_must zpool export $MMP_POOL

log_pass "multihost=on|off active pool activity checks passed"
