;+
; Project     : HESSI
;                  
; Name        : MK_DIR
;               
; Purpose     : wrapper around FILE_MKDIR that catches errors
;                             
; Category    : system utility
;               
; Syntax      : IDL> mk_dir,dir
;
; Input       : DIR = scalar or array of directory names to create
;                                        
; Outputs     : PATH = created DIR names with full path
;                   
; History     : 17 Apr 2003, Zarro (EER/GSFC)
;               13 Apr 2004, Zarro (L-3Com/GSFC) - added CHMOD
;                1 Oct 2011, Zarro (ADNET) - added ERR keyword
;               10 Jan 2019, Zarro (ADNET) - pass _extra to FILE_MKDIR
;               17 Apr 2022, Zarro (ADNET) - added check for DIR name in current directory
;                2 Jul 2026, Zarro (Retired) - improved error checking
;
; Contact     : dzarro@solar.stanford.edu
;-    

pro mk_dir,dir,_ref_extra=extra,err=err,path=path,verbose=verbose

err=''
verbose=keyword_set(verbose)
v54=since_version('5.4')

ndir=n_elements(dir)
if ndir eq 0 then return
path=strarr(ndir)

for i=0,ndir-1 do begin

 error=0
 catch,error
 if error ne 0 then begin
  err=err_state()
  mprint,err,_extra=extra
  message,/reset
  catch,/cancel
  continue
 endif

 dname=strtrim(dir[i],2)
 dname=full_path(dname)

 if valid_dir(dname) then begin
  path[i]=dname 
  continue
 endif
 
 if v54 then file_mkdir,dname,_extra=extra else espawn,'mkdir '+dname,/noshell,_extra=extra

 if ~file_test(dname,/dir) then begin
  err='Failed to create - '+dname
  mprint,err,_extra=extra
  continue
 endif
 
 if verbose then mprint,'Successfully created - '+dname,_extra=extra
 if is_struct(extra) then chmod,dname,_extra=extra
 path[i]=dname
 
endfor

if ndir eq 1 then path=path[0]

return & end
