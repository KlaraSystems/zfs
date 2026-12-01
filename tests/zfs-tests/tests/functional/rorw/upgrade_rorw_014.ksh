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
# an active SMB usershare of a dataset.
#
# STRATEGY:
# 1. Create a pool and enable sharesmb (Samba usershare)
# 2. Export and import the pool read-only; verify the share remains
# 3. Set readonly=off; verify writes succeed and the share remains
#

verify_runnable "global"

is_linux || log_unsupported "SMB usershare checks only implemented for Linux"
[[ -d /var/lib/samba/usershares ]] || \
    log_unsupported "Samba usershares disabled"

typeset shared_fs=""
typeset share_name=""

function cleanup
{
	if [[ -n $shared_fs ]] && datasetexists "$shared_fs"; then
		zfs set sharesmb=off "$shared_fs" || true
	fi
	if [[ -n $share_name ]]; then
		rm -f "/var/lib/samba/usershares/$share_name"
	fi
	rorw_cleanup
}

log_assert "ro->rw upgrade succeeds with an active SMB usershare"
log_onexit cleanup

RORW_FS_COUNT=1
rorw_setup_stripe

shared_fs="$(rorw_fs_name 1)"
# Samba usershare name maps '-' and '/' to '_'.
share_name="${shared_fs//[-\/]/_}"

log_must zfs set sharesmb=on "$shared_fs"
log_must is_shared_smb "$shared_fs"

rorw_export_import_readonly
log_must is_shared_smb "$shared_fs"
rorw_verify_readonly

rorw_upgrade_and_verify
log_must is_shared_smb "$shared_fs"

log_must zfs set sharesmb=off "$shared_fs"
shared_fs=""
rm -f "/var/lib/samba/usershares/$share_name"
share_name=""

log_pass "Filesystem successfully upgraded from ro to rw while samba shared"
