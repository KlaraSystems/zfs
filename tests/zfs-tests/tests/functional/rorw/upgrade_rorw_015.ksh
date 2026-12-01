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
# Upgrading a pool imported read-only to read-write should succeed with
# an active reader, without disrupting reads through an open FD.
#
# STRATEGY:
# 1. Create a pool with writable filesystems and seed data
# 2. Export and import the pool read-only
# 3. Open the seed file via a shell FD and start the reader helper
# 4. Set readonly=off; verify writes succeed and both readers still work
#

verify_runnable "global"

typeset reader_pid=""
typeset fifo="$TEST_BASE_DIR/rorw_reader_fifo.$$"

function cleanup
{
	exec 9<&-
	if [[ -n $reader_pid ]]; then
		[[ -p $fifo ]] && echo stop > "$fifo" 2>/dev/null
		kill "$reader_pid" 2>/dev/null
		wait "$reader_pid" 2>/dev/null
		reader_pid=""
	fi
	rm -f "$fifo"
	rorw_cleanup
}

log_assert "ro->rw upgrade does not disrupt open readers"
log_onexit cleanup

RORW_FS_COUNT=1
rorw_setup_stripe
rorw_export_import_readonly
rorw_verify_readonly

typeset fs="$(rorw_fs_name 1)"
typeset dir="$(rorw_mnt_dir 1)"
typeset file="$dir/$RORW_TESTFILE"

# Hold an open FD across the upgrade; do not consume it until afterward.
exec 9< "$file"

log_must mkfifo "$fifo"
reader "$file" < "$fifo" &
reader_pid=$!
log_must kill -0 "$reader_pid"

# Upgrade without rewriting the seed file the readers hold open.
log_must zpool set readonly=off "$RORW_POOL"
log_must test "$(get_pool_prop readonly "$RORW_POOL")" == "off"
log_must test "$(get_prop readonly "$fs")" == "off"
log_must eval "echo $RORW_CONTENT_RW > $dir/new-after-upgrade"
log_must test "$(cat "$dir/new-after-upgrade")" == "$RORW_CONTENT_RW"

# Seed file still readable via the held FD and by path.
log_must test "$(cat <&9)" == "$RORW_CONTENT_RO"
log_must test "$(cat "$file")" == "$RORW_CONTENT_RO"
log_must kill -0 "$reader_pid"

echo stop > "$fifo"
wait "$reader_pid"
typeset rc=$?
reader_pid=""
((rc == 0)) || log_fail "reader exited $rc (expected 0)"

exec 9<&-
rm -f "$fifo"

log_pass "Successfully upgraded from ro to rw without disrupting reads"
