;+
; Project     : HESSI
;
; Name        : FILE_DECOMPRESS
;
; Purpose     : Decompress .zip, .gz, and .Z files
;               in a platform/OS independent way
;
; Category    : system, utility
;
; Syntax      : file_decompress,file,out_dir=out_dir,local_name=local_name
;
; Inputs      : FILE = file name
; 
; Keywords    : ERR = error string
;               OUT_DIR = output directory [def = current]
;               LOCAL_FILE = name of decompressed file
;               NO_CACHE/CLOBBER = skip checking last decompressed file
;
; History     : January 31, 2016, Zarro (ADNET) - written
;               July 2, 2026, Zarro (Retired) - added support for decompressing .Z files on Windows
;
; Contact     : dzarro@solar.stanford.edu
;-

pro file_decompress,file,err=err,_ref_extra=extra,verbose=verbose,$
               local_file=local_file,out_dir=out_dir,no_cache=no_cache,clobber=clobber

local_file=''
verbose=keyword_set(verbose)
clobber=keyword_set(clobber) || keyword_set(no_cache)

if ~valid_file(file,err=err) then return
dfile=full_path(file)
if ~is_compressed(dfile) then begin
 err='Input file not compressed.'
 mprint,err,_extra=extra
 return
endif

if is_string(out_dir) then dpath=full_path(out_dir) else dpath=file_dirname(dfile)
if ~valid_dir(dpath,err=err,/create) then return

local_file=concat_dir(dpath,file_basename(dfile))
pos=strpos(local_file,'.',/reverse_search)
local_file=strmid(local_file,0,pos)
have_file=file_test(local_file,/regular)

if have_file && (file_age(local_file,/days) lt 1.) && ~clobber then begin
 if verbose then mprint,'File already compressed - '+local_file,_extra=extra
 return
endif

case 1 of
 stregex(file,'\.gz$',/bool) : file_gunzip,dfile,local_file,_extra=extra,verbose=verbose
 stregex(file,'\.zip$',/bool) : file_unzip,dfile,dpath,_extra=extra
 stregex(file,'\.Z$',/bool) : file_zunzip,dfile,out_dir=dpath,err=err,verbose=verbose
 else: err='Unrecognized compressed file.'
endcase

if ~file_test(local_file,/regular) then begin
 err='Failed to decompress file - '+local_file
 mprint,err,_extra=extra
 local_file=''
 return
endif
 

file_chmod,local_file,/a_read,/a_write
file_touch,local_file

if verbose then mprint,'Decompressed file - '+local_file,_extra=extra

return & end
