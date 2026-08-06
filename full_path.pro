;+
; Project     : VSO
;
; Name        : FULL_PATH
;
; Purpose     : Return full path to file or directory
;
; Category    : utility system
;
; Inputs      : PATH = FILE or DIRECTORY
;
; Outputs     : DPATH = full path to file or directory
;
; Keywords    : ERR = error message
;               EXPAND_ENVIRONMENT = expand $PATH environment variable
;
; History     : 25-Jun-2026, Zarro (Retired) - written
;
; Contact     : DZARRO@SOLAR.STANFORD.EDU
;-

function full_path,path,err=err,_extra=extra,expand_environment=expand_environment

if is_blank(path) then return,''
cd,current=current
dpath=strtrim(path[0],2)
no_expand=~keyword_set(expand_environment)
dpath=local_name(dpath,no_expand=no_expand,_extra=extra)
opath=file_dirname(dpath)
if (opath eq '.') || (opath eq '') then begin
 opath=current
 obase=file_basename(dpath)
 dpath=concat_dir(opath,obase)
endif

return,dpath
end