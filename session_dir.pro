;+
; Project     : SOHO - CDS
;
; Name        : TEMP_DIR
;
; Purpose     : Create a temporary session directory
;
; Category    : Utility
;
; Syntax      : IDL> sub_dir=session_dir()
;
; Inputs      : NAME = name of subdirectory with session directory (optional)
;
; Outputs     : SESSION_DIR = sub directory with unique name in temp directory
;
; Keywords    : ERR = error string
;               NEW = set to create new subdir [def = return last]
;               EMPTY = set to empty/clear subdir if it exists
;               USER_NAME - set to use USER_NAME instead of SESSION_ID
;
; History     : 3-Aug-2017, Zarro (ADNET) - Written
;               3-Mar-2022, Zarro (ADNET) - Added /EMPTY
;               5-Jul-2026, Zarro (Retired) - Add USER_NAME
;
; Contact     : DZARRO@SOLAR.STANFORD.EDU
;-

function session_dir,name,_ref_extra=extra,new=new,err=err,empty=empty,user_name=user_name

common session_dir,last_sid

err=''
new=keyword_set(new)

if keyword_set(user_name) then sid=get_user() else begin
 if is_string(last_sid) && ~new then sid=last_sid else sid=session_id()
endelse

top=get_temp_dir()
if is_string(name) then top=concat_dir(top,name) 
sdir=concat_dir(top,sid)

last_sid=sid
if file_test(sdir,/dir) then begin
 if keyword_set(empty) then file_delete,sdir,/quiet,/recursive else return,sdir
endif   

mk_dir,sdir,/a_write,/a_read,_extra=extra,err=err

if is_string(err) then return,top

return,sdir

end
