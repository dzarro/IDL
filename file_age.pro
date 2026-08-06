;+
; Project     : VSO
;
; Name        : FILE_AGE
;
; Purpose     : Return age of a file
;
; Category    : utility system
;
; Inputs      : FILE = file name
;
; Outputs     : AGE = age in seconds
;
; Keywords    : ERR = error message
;               DAYS = set for age in days
;
; History     : 20-Jul-2026, Zarro (Retired) - written
;
; Contact     : DZARRO@SOLAR.STANFORD.EDU
;-

function file_age,file,days=days,err=err,ref_extra=extra

err=''

if ~valid_file(file,path=path,_extra=extra,err=err) then return,-1.d

ftime=file_time(path,/tai,err=err)

if is_string(err) then return,-1.d

ctime=anytim2tai(!stime)

age=ctime-ftime

secs_per_day=3600.*24.d
if keyword_set(days) then age=age/secs_per_day

return,age & end