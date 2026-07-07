function valid_dir,dir,create=create,err=err,path=path,_extra=extra

err=''
create=keyword_set(create)
path=''

if is_blank(dir) then begin
 err='Input path must be non-blank string.'
 mprint,err,_extra=extra
 return,0b
endif

dname=strtrim(dir[0])
path=full_path(dname,_extra=extra)
if file_test(path,/directory) then return,1b

if create then begin
 mk_dir,path,err=err,_extra=extra
 if is_blank(err) then return,1b
endif 

path=''

return,0b

;if ~file_test(path,/directory) then begin
;err='Input path not found - '+path+' (Need to create).'
; mprint,err,_extra=extra
;return,0b
;endif

;return,1b

end