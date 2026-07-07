function full_path,path,err=err,_extra=extra

cd,current=current
if is_blank(path) then return,''

dpath=strtrim(path[0],2)
dpath=local_name(dpath,/no_expand,_extra=extra)
opath=file_dirname(dpath)
if (opath eq '.') || (opath eq '') then begin
 opath=current
 obase=file_basename(dpath)
 dpath=concat_dir(opath,obase)
endif

return,dpath
end