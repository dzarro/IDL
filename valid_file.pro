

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

path=file_dirname(dname)

return,1b

end