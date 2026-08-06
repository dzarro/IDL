;+
; Project     : VSO
;
; Name        : VALID_FILE
;
; Purpose     : Validate file exists
;
; Category    : utility system
;
; Inputs      : FILE = File to validate
;
; Outputs     : None
;
; Keywords    : PATH = full path to file
;               ERR = error message
;
; History     : 25-Jun-2026, Zarro (Retired) - written
;
; Contact     : DZARRO@SOLAR.STANFORD.EDU
;-

function valid_file,file,err=err,_extra=extra,path=path

err=''
path=''

if is_blank(file) then begin
 err='Input file must be non-blank string.'
 mprint,err,_extra=extra
 return,0b
endif

dname=strtrim(file[0],2)
dname=full_path(dname,_extra=extra)

if ~file_test(dname,/regular) then begin
 err='Input file not found.'
 mprint,err,_extra=extra
 return,0b
endif

path=dname

return,1b

end