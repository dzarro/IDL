;+
; Project     : VSO
;
; Name        : SSW_MIRROR
;
; Purpose     : Mirror an SSW directory (and its subdirectories) 
;
; Category    : utility system sockets 
;
; Syntax      : IDL> ssw_mirror,target
;
; Inputs      : DIR_NAME = target directory name to mirror 
;                        = or package file name with keywords (cf. PERL/Mirror)
;
; Outputs     : None
;
; Keywords    : ERR = error string
;               RUN = set to actually execute mirror
;               LOG = summary log
;               VERBOSE = set to print log 
;
; History     : 13 February 2020, Zarro (ADNET) - written
;               13 November 2025, Zarro (Consultant/Retired) - fixed bug with restoring from common
;               12 December 2026, Zarro (Consultant/Retired) - removed $SSW requirement for target directory name
;
; Contact     : dzarro@solar.stanford.edu
;-

pro ssw_mirror,target,err=err,_ref_extra=extra,run=run,package=package

common ssw_mirror,sav_m,sav_target

err=''
ssw=chklog('SSW')
if is_blank(ssw) then begin
 err='$SSW not defined'
 mprint,err,_extra=extra
 return
endif

use_package=0b
case 1 of
 file_test2(target,/dir,/exp): source=str_local(str_rep(str_env(target),ssw,ssw_server()+'/solarsoft'),/unix)
 file_test2(target,/file,/exp): use_package=1b
 file_test2(package,/file,/exp): begin target=package & use_package=1b & end
 else: err='Missing/invalid target directory or package name'
endcase
 
if is_string(err) then begin
 mprint,err,_extra=extra
 return
endif

if keyword_set(run) then begin
 if obj_valid(sav_m) then begin
  if is_string(sav_target) then ok=sav_target eq target else ok=0b
  if ~ok then begin
   mprint,'Ignoring last scan as target changed from before /run',_extra=extra
   obj_destroy,sav_m
  endif 
 endif 
endif else begin
 if obj_valid(sav_m) then obj_destroy,sav_m
endelse

if ~obj_valid(sav_m) then sav_m=obj_new('mirror',_extra=extra)
 
if use_package then sav_m->mirror,target,_extra=extra,err=err,run=run else $
 sav_m->mirror,source,target,_extra=extra,err=err,run=run

if keyword_set(run) then begin
 if obj_valid(sav_m) then obj_destroy,sav_m 
 sav_target=''
endif else sav_target=target

return & end
