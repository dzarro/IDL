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
 
 ;dpath=chklog(dir[i],/pre)
 ;if is_blank(dpath) then continue
 
 if valid_dir(dname,path=dpath) then path[i]=dpath else begin
 
 dpath=full_path(dname)
 
 ;odir=file_dirname(opath)
 ;if ~file_test(odir,/write) then begin
 ; err='No write access to - '+odir
 ; mprint,err,_extra=extra
 ;continue
 ;endif
 
  if v54 then file_mkdir,dpath,_extra=extra else espawn,'mkdir '+dpath,/noshell,_extra=extra

  if ~file_test(dpath,/dir) then begin
   err='Failed to create - '+dpath
   mprint,err,_extra=extra
   continue
  endif
 
  if verbose then mprint,'Successfully created - '+dpath,_extra=extra
  if is_struct(extra) then chmod,dpath,_extra=extra
  path[i]=dpath
 endelse
 
endfor

if ndir eq 1 then path=path[0]

return & end
