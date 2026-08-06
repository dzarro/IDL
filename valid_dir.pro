;+
; Project     : VSO
;
; Name        : VALID_DIR
;
; Purpose     : Validate directory exists
;
; Category    : utility system
;
; Inputs      : FILE = File to validate
;
; Outputs     : None
;
; Keywords    : PATH = full path to directory
;               ERR = error message
;
; History     : 25-Jun-2026, Zarro (Retired) - written
;
; Contact     : DZARRO@SOLAR.STANFORD.EDU
;-

function valid_dir,dir,err=err,path=path,_extra=extra

err=''
create=keyword_set(create)
path=''

if is_blank(dir) then begin
 err='Input directory must be non-blank string.'
 mprint,err,_extra=extra
 return,0b
endif

dname=strtrim(dir[0])
dname=full_path(dname,_extra=extra)

if ~file_test(dname,/directory) then begin
 err='Input directory not found.'
 mprint,err,_extra=extra
 return,0b
endif

path=dname

return,1b

end