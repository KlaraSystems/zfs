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
# trim or initialize is in progress.
#
# STRATEGY:
# 1. Create a pool with writable filesystems
# 2. Start a slow trim (and later an initialize), then export/import RO
# 3. Set readonly=off; verify writes succeed and the op is still active
#

verify_runnable "global"

function trim_prog_line # pool disk
{
	typeset pool="$1"
	typeset disk="$2"
	zpool status -t "$pool" | grep "$disk" | grep "[[:digit:]]* trimmed"
}

function trim_progress # pool disk
{
	trim_prog_line "$1" "$2" | sed 's/.*(\([0-9]\{1,\}\)% trimmed.*/\1/g'
}

function initialize_prog_line # pool disk
{
	typeset pool="$1"
	typeset disk="$2"
	zpool status -i "$pool" | grep "$disk" | \
	    grep "[[:digit:]]* initialized"
}

log_assert "ro->rw upgrade succeeds during trim or initialize"
log_onexit rorw_cleanup

# Large sparse vdev keeps trim/initialize from finishing instantly.
RORW_VDEV_SIZE=$((10 * 1024 * 1024 * 1024))
RORW_FS_COUNT=1

#
# Trim: start slowly so it is still active across the RO cycle.
#
rorw_create_vdevs 1
rorw_create_pool stripe
rorw_create_filesystems

typeset vdev="${RORW_VDEVS[0]}"
log_must zpool trim -r 1 "$RORW_POOL"
sleep 2
typeset progress
progress="$(trim_progress "$RORW_POOL" "$vdev")"
[[ -z $progress ]] && log_fail "Trimming did not start"

rorw_export_import_readonly
rorw_verify_readonly

rorw_upgrade_and_verify
progress="$(trim_progress "$RORW_POOL" "$vdev")"
[[ -z $progress ]] && log_fail "Trimming did not resume after upgrade"
log_mustnot eval "trim_prog_line $RORW_POOL $vdev | grep suspended"
log_must zpool trim -c "$RORW_POOL"

rorw_cleanup

#
# Initialize: suspend before export so state is deterministic.
#
rorw_create_vdevs 1
rorw_create_pool stripe
rorw_create_filesystems
vdev="${RORW_VDEVS[0]}"

log_must zpool initialize "$RORW_POOL"
log_must zpool initialize -s "$RORW_POOL" "$vdev"
log_must eval "initialize_prog_line $RORW_POOL $vdev | grep suspended"

rorw_export_import_readonly
rorw_verify_readonly

rorw_upgrade_and_verify
log_must eval "initialize_prog_line $RORW_POOL $vdev | grep suspended"
log_must zpool initialize "$RORW_POOL" "$vdev"
log_mustnot eval "initialize_prog_line $RORW_POOL $vdev | grep suspended"
log_must zpool initialize -c "$RORW_POOL"

log_pass "Filesystem successfully upgraded from ro to rw during trim/initialize"
