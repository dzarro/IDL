;+
; Project     : VSO
;
; Name        : MIRROR__DEFINE
;
; Purpose     : Define a Mirror class to mirror files and/or directories
;               from a remote source to a local target
;
; Category    : utility system sockets objects
;
; Syntax      : IDL> m=mirror()
;               
;               Set/change source/target
;               IDL> m->set,source=source,target=target 
;
;               Run and recurse over subdirectories
;               IDL> m->mirror,/recurse,/run
;
;               Read and run from a package file
;               IDL> m->mirror,'package.txt',/run
;
; Example     : IDL> m=mirror()
;               IDL> source='https://sohowww.nascom.nasa.gov/solarsoft/gen/idl'
;               IDL> target='$SSW/gen/idl'
;               IDL> m->mirror,source,target
;               or
;               IDL> m->set,source=source,target=target
;               IDL> m->mirror,/run,/recurse,/verbose
;
; Init Inputs : SOURCE = source site to mirror from (URL)
;               TARGET = target site to mirror to (writeable directory)
; 
; Run inputs  : PACKAGE = package file (similar to PERL/MIRROR)  
;
; Outputs     : None
;
; Keywords    : ERR = error string
;               RUN = set to actually execute mirror
;               RECURSE = set to recurse over directories [def]
;               DIRECTORY_ONLY = set to only compare/mirror directories
;               DO_DELETES = set to delete target files/directories not on source [def = 1]
;               KEEP_DIRECTORIES = set do not delete directories
;               KEEP_LINKS = set to not delete link files/directories
;               NO_SNAPSHOT = don't check last cache. Mirror will
;               save a snapshot of the last target and source files
;               for each directory it mirrors. It will check this
;               cache to speed up mirroring next time. You can
;               override this checking by setting /NO_SNAPSHOT
;               FORCE = force mirroring regardless of file size or time. 
;               VERBOSE = print progress 
;               DETAILS = set for more detailed progress (1,2 for more detail)
;               LOCAL_IGNORE = Regexp of local files/directories to ignore (target files will not be updated/deleted)
;               GET_PATT = Regexp of source pathnames to retrieve
;               EXCLUDE_PATT = Regexp of source files/directories to not mirror (existing target files/directories will be deleted)
;               GET_NEWER = only download source files if they are newer than target versions
;               deleted)
;
; History     : 31-Dec-2018, Zarro (ADNET/GSFC) 
;                - first written during 2019 Gov't shutdown
;                - designed to emulate Perl/Mirror 
;               18-Jul-2019, Zarro (ADNET/GSFC)
;                - added Windows support
;               10-Jan-2020, Zarro (ADNET)
;                - vectorized and accelerated with REM_ELEM (thanks Richard, RIP)
;                6-May-2020, Zarro (ADNET)
;                - added caching of file time stamps to speed processing
;               27-Oct-2020, Zarro (ADNET)
;                - vectorized further
;                3-Jan-2021, Zarro (ADNET)
;                - used HASH for faster caching of search results
;                5-May-2022, Zarro (ADNET)
;                - fixed bug with HASH (after extended pandemic-related hiatus)
;                12-November-2025 (Consultant/Retired)
;                 - implemented extensive enhancements to support Linux and Windows
;                19-November-2026 (Consultant/Retired)
;                 - fixed bugs with LOCAL_IGNORE, updating snapshot files, and saving/restoring run states
;                 9-December-2026 (Consultant/Retired)
;                 - corrected behavior of GET_PATT and FORCE keywords
;
;Contact       : dzarro@solar.stanford.edu
;------------------------------------------------------------------

function mirror::init,source,target,_ref_extra=extra                                                                   

self.sfiles=ptr_new('',/all)
self.tfiles=ptr_new('',/all)
self.sdirs=ptr_new('',/all)
self.tdirs=ptr_new('',/all)
self.new=ptr_new('',/all)
self.old=ptr_new('',/all)
self.diff=ptr_new('',/all)
self.ulist=ptr_new('',/all)
self.log=ptr_new('',/all)
self->set,source=source,target=target,_extra=extra
self.file_cache=hash()
self.dir_cache=hash()
self.hash=hash()
self.recurse=1b
self.do_deletes=1b
self->log,'Initializing Mirror',_extra=extra
return,1                                                                                          
end     

;---------------------------------------------------------------------------
function mirror::snap_remove,files,_ref_extra=extra

return,str_remove(files,self->snap_file(),_extra=extra)

end

;-------------------------------------------------------------------------
pro mirror::mirror,source,target,_extra=extra,err=err,run=run,$
                append=append,log=log,package=package

err=''
run=keyword_set(run)
self->reset

pack=''
if is_string(source) && is_blank(target) then pack=source
if is_blank(self.source) && is_blank(self.target) && is_string(package) then pack=source  
if is_string(pack) then begin
 self->execute,pack,_extra=extra,err=err,run=run
 log=self->get_log()
 return
endif

main=~stregex(get_caller(),'\:\:mirror',/fold,/bool)
if main then stime=anytim2tai(!stime)

temp=obj_struct(self)
if exist(extra) then extra=fix_extra(extra,temp)

self->set,source=source,target=target,_extra=extra,err=err
if is_string(err) then return

if main then begin
 self->log,['','Mirroring '+self.source+' => '+self.target],_extra=extra,/verbose
 
 if file_basename(self.source) ne file_basename(self.target) then begin
  self->log,'Warning => source and target have different last directory names',_extra=extra,/verbose
 endif
 
 ;-- mirror sources matching GET_PATT
 
 if is_string(self.get_patt) then begin
  chk=stregex(get_caller(),'\:\:pattern',/fold,/bool)
  if ~chk then begin
   self->pattern,_extra=extra,err=err,run=run,count=count
   if count ne 0 then return else self->log,['Trying to search for files matching: '+self.get_patt,''],_extra=extra
  endif
 endif

endif

if ~keyword_set(append) then self->set,log=''

;-- process directories first

self->set,/do_directory

;-- recover last directory search state

found=0b
if run then self->restore_state,found=found,_extra=extra,err=err
   
if is_blank(err) && found then begin
 self->log,['','Using results of last directory scan'],_extra=extra,/no_repeat
 no_changes=self->no_changes()
endif else begin

 if is_string(self.local_ignore) then begin
  if stregex(str_local(self.target,/unix),self.local_ignore,/bool) then begin
   self->log,'Ignoring '+self.target,_extra=extra
   goto,skip
  endif
 endif

 if is_string(self.exclude_patt) then begin
  if stregex(str_local(self.target,/unix),self.exclude_patt,/bool) then begin
   self->log,'Excluding '+self.target,_extra=extra
   goto,skip
  endif
 endif
 
;-- search target for file and directories, and cache for later

 self->search_dir,_extra=extra,err=err
 
 if is_blank(err) then begin
  self->compare,err=err,_extra=extra
  if is_blank(err) then begin
   no_changes=self->no_changes()
   if ~run then self->save_state,_extra=extra,err=err
  endif
 endif
 
endelse

if is_string(err) then begin
 self->log,'Skipping: '+self.source,_extra=extra
 goto,skip
endif

;no_changes=self->no_changes()
if ~run && no_changes then self->log,'No directory changes',_extra=extra,/verbose

if run then begin
 odir=self.target
 if ~file_test(odir,/direc) then begin
  mk_dir,odir,err=err,/disable
  if is_blank(err) then self->log,'Created target directory - '+odir,_extra=extra else begin
   self->log,log,err,_extra=extra,/error
   goto,skip
  endelse
 endif
endif

if ~no_changes then begin
 if ~run then  self->changes,_extra=extra
 if run then begin

;-- delete old directories

  if (self->ocount() gt 0) then self->del_dir,*self.old,_extra=extra

;-- create new directories

  if (self->ncount() gt 0) then begin
   new_dirs=concat_dir(self.target,file_basename(*self.new))
   self->mk_dir,new_dirs,_extra=extra
  endif
 
 endif
endif

if run then self->delete_state,_extra=extra,err=err

;-- compare files

if ~self.directory_only then begin
 self->set,do_directory=0b
  
;-- recover last scan search state

 found=0b
 if run then self->restore_state,found=found,_extra=extra,err=err
 
 if is_blank(err) && found then begin
  self->log,['','Using results of last file scan'],_extra=extra,/no_repeat
  no_changes=self->no_changes()
 endif else begin
  self->compare,err=err,_extra=extra
  if is_blank(err) then begin
   no_changes=self->no_changes()
   if ~run then self->save_state,_extra=extra,err=err
  endif
 endelse 

 if is_string(err) then begin
  self->log,'Skipping '+self.source,_extra=extra
  goto,skip
 endif
 
 ;no_changes=self->no_changes()
 
 if ~run && no_changes then self->log,'No file changes',_extra=extra,/verb
 
;-- process files
 
 if ~no_changes then begin
   
  if ~run then self->changes,_extra=extra

  if run then begin
    
;-- delete old files

   if (self->ocount() gt 0) then self->del_file,*self.old,_extra=extra

;-- copy new/modified files

   ufiles=get_uniq( [temporary(self->new()),temporary(self->diff())] )
   self->copy,ufiles,_extra=extra
  
  endif
 endif

 if run then begin
  self->snap_save,_extra=extra
  self->delete_state,_extra=extra
 endif
 
endif

;-- recurse to next directory

skip: 

if self.recurse then begin

 ucount=self->ucount()
 if ucount gt 0 then begin
  udirs=self->ulist()
  ubdirs=file_basename(udirs)
  sdirs=self.source+'/'+ubdirs
  tdirs=concat_dir(self.target,ubdirs) 
  for i=0,ucount-1 do begin 
   self->set,source=sdirs[i],target=tdirs[i],err=err
   if is_string(err) then continue
   self->mirror,run=run,recurse=self.recurse,_extra=extra,/append 
  endfor
 endif
endif

if main then begin
 if run then rmess='Mirror' else rmess='Search'
 self->log,['',rmess+' completed at: '+!stime],_extra=extra,/verbose
 etime=anytim2tai(!stime)
 self->log,'Elapsed time (secs) = '+trim2(str_format(etime-stime,'(f12.2)')),_extra=extra,/verbose
 if run then begin
  if is_string(self.update_log) then begin
   status=write_ascii(self.update_log,self->get_log())  ;,/update)
   self->log,'Wrote log file to: '+self.update_log,_extra=extra
  endif
 endif else begin
  self->log,'Use /run to execute actual mirror',_extra=extra,/verbose
 endelse
endif

if arg_present(log) then log=self->get_log()

return
end

;-----------------------------------------------------------------------------------------------
;-- find all sources matching GET_PATT

pro mirror::match_pattern,sources,targets,count=count,_extra=extra

sources='' & targets='' & count=0

self->log,'Assembling list of subdirectories for '+self.source,_extra=extra
sock_directory,self.source,sdirs,count=count
if count eq 0 then begin
 self->log,'No source subdirectories found',_extra=extra
 return
endif

chk=where(stregex(sdirs,self.get_patt,/bool),count)
if count eq 0 then begin
 self->log,'No source directories matching: '+self.get_patt,_extra=extra
 return
endif
   
sources=sdirs[chk]
targets=str_repv(sources,self.source,self.target)
if is_windows() then targets=str_repv(targets,'/',get_delim()) else $
 targets=str_repv(targets,'\',get_delim())
 
return & end

;-----------------------------------------------------------------------------------------------
pro mirror::pattern,_extra=extra,err=err,count=count

count=0 & err=''
self->match_pattern,sources,targets,count=count,_extra=extra
if count eq 0 then return

for i=0,count-1 do begin
 err=''
 self->mirror,sources[i],targets[i],_extra=extra,err=err,recurse=0
 if is_string(err) then self->log,err,_extra,/error
endfor

return & end
;---------------------------------------------------------------

function mirror::key

return,self.target+'_'+trim2(fix(self.do_directory))

end

;---------------------------------------------------------------
; save results of last scan

pro mirror::save_state,_extra=extra,err=err

err=''

results={target:self.target,source:self.source,new_snapshot:self.new_snapshot,keep_directories:self.keep_directories,$
         do_deletes:self.do_deletes,keep_links:self.keep_links,force:self.force,get_newer:self.get_newer}
		 
state={new:*self.new,old:*self.old,diff:*self.diff,ulist:*self.ulist,results:results}    
update_hash,self.hash,self->key(),state,_extra=extra,err=err,/no_copy

if is_string(err) then self->log,err,_extra=extra,/error

return
end

;--------------------------------------------------------------
;-- restore results of last scan

pro mirror::restore_state,found=found,_extra=extra,err=err

err=''
found=0b

update_hash,self.hash,self->key(),state,_extra=extra,err=err,/get,/no_copy

if self.do_directory then item='directory' else item='file'

if is_string(err) || ~is_struct(state) then begin
 if ~is_struct(state) then self->log,'No previous scan '+item+' results found',_extra=extra
 if is_string(err) then self->log,err,_extra=extra,/error
 return
endif

if self->same_state(state,_extra=extra) then begin
 self->set,new=state.new,old=state.old,diff=state.diff,ulist=state.ulist
 struct_assign,state.results,self,/nozero
 if is_struct(extra) then struct_assign,extra,self,/nozero
 found=1b
endif else begin
 err='Corrupted previous scan '+item+' results'
 self->log,err,_extra=extra,/error
 return
endelse

return

end

;-------------------------------------------------------------------------------
;-- update SELF 

pro mirror::update_self,stc

if ~is_struct(stc) then return
ntags=n_tags(stc) & tags=tag_names(stc)

for i=0,ntags-1 do begin
 sz=size(stc.(i),/type)
 if (sz eq 10) || (sz eq 11) then continue
 if ~is_struct(temp) then temp=create_struct(tags[i],stc.(i)) else temp=create_struct(temp,tags[i],stc.(i))
endfor

if is_struct(temp) then struct_assign,temp,self,/nozero

end
;---------------------------------------------------------------
;-- compare states of previous and current scans

function mirror::same_state,state,_extra=extra

if ~is_struct(state) then return,0b

same=( (state.results).target eq self.target) && ( (state.results).source eq self.source)
    	 
return,same
end

;--------------------------------------------------------------
;--- clear state

pro mirror::delete_state,_ref_extra=extra,err=err

err=''
update_hash,self.hash,self->key(),state,_extra=extra,err=err,/del
self->log,err,_extra=extra,/error

return
end
   
;------------------------------------------------------------
;-- return snapshot file name

function mirror::snap_name

return,'.mirror'

end
  
;---------------------------------------------------------------
;-- return snapshot file name with path

function mirror::snap_file

snap_name=self->snap_name()

return,concat_dir(self.target,snap_name)

end

;---------------------------------------------------------------
;-- check if snapshot file exists

function mirror::snap_have,_ref_extra=extra,err=err

err=''
sfile=self->snap_file()
chk=file_test(sfile,/reg)
if ~chk then begin
 err='Missing snapshot file'
 self->log,err,_extra=extra,/error
endif

return,chk
end

;------------------------------------------------------------------------------------------
;-- extract file names from URL listing 

function mirror::extract,listing,count=count

files=''
count=0

spec='[^\/\?\:\=\;\,\\]+'
delim=''

sdate='> *([0-9]{4}-[0-9]{2}-[0-9]{2} *[0-9]{2}:[0-9]{2}) *<'
chk1=stregex(listing,'<a href="('+spec+')'+delim+'">'+spec+delim+'</a>.+'+sdate+'.+',/ext,/sub)

files=trim2(comdim2(chk1[1,*]))
dates=trim2(comdim2(chk1[2,*])) 
chk2=where(files ne '' and dates ne '',count)
nlist=n_elements(listing)

if count eq 0 then files='' else begin
 if count lt nlist then files=files[chk2] 
 files=ascii_decode(files)
endelse

files=comdim2(files,/no_copy)

return,files & end
 
;---------------------------------------------------------------
;-- check if source and directory snapshots are different

pro mirror::snap_compare,diff,_ref_extra=extra,err=err

err='' 
diff=''
if ~self->snap_have(err=err,_extra=extra) then return

sfile=self->snap_file()
error=0
catch,error
if (error ne 0) then begin
 err=err_state()
 catch,/cancel
 message,/reset
 self.new_snapshot=1b
 self->log,err,_extra=extra,/error
 return
endif

restore,sfile
if (n_elements(snap_source_sav) eq 0) || (n_elements(snap_target_sav) eq 0) then begin
 err='Missing components in snapshot file'
 self->log,err,_extra=extra,/error
 self.new_snapshot=1b
 return
endif

;-- compare with latest saved snapshots

;-- get current source snapshot

self->snap_url,snap_source,err=err,_extra=extra,count=scount
if is_string(err) || (scount eq 0) then return

;-- get current target snapshot

self->snap_dir,snap_target,err=err,_extra=extra,count=tcount,/cache
if is_string(err) || (tcount eq 0) then return

;-- compare snapshots

same_source=array_equal(snap_source,snap_source_sav)
same_target=array_equal(snap_target,snap_target_sav)

;-- find files changed on source

dsfiles=''
if ~same_source then begin
 self.new_snapshot=1b
 dsource=str_difference(snap_source,snap_source_sav,count=dscount)
 if dscount gt 0 then begin
  dsfiles=self->extract(dsource,count=dscount)
  if dscount gt 0 then for i=0,dscount-1 do self->log,'Unmatched source file: '+dsfiles[i],_extra=extra,1
 endif
endif

;-- find files changed on target

dtfiles=''
if ~same_target then begin
 self.new_snapshot=1b
 dtarget=str_difference(snap_target,snap_target_sav,count=dtcount)
 if dtcount gt 0 then begin
  dtlist=stregex(dtarget,'([^|]+)\|([^|]+)\|([^|]+)',/sub,/ext)
  dtfiles=dtlist[1,*]
  dtfiles=comdim2(dtfiles,/no_copy)
  dtfiles=self->snap_remove(dtfiles,count=dtcount)
  if dtcount gt 0 then begin
   dtfiles=file_basename(dtfiles)
   for i=0,dtcount-1 do self->log,'Unmatched target file: '+dtfiles[i],_extra=extra,1
  endif
 endif 
endif

ncount=self->ncount()
ocount=self->ocount()
tfiles=[temporary(dsfiles),temporary(dtfiles)]
dfiles=rem_blanks(get_uniq(tfiles),count=dcount)

if dcount gt 0 then begin
 if (ncount gt 0) then dfiles=str_remove(dfiles,file_basename(*self.new),count=dcount)
 if (ocount gt 0) then dfiles=str_remove(dfiles,file_basename(*self.old),count=dcount)
 if dcount eq 1 then dfiles=dfiles[0]
 if dcount gt 0 then diff=self.source+'/'+file_basename(dfiles)
 self->log,['Source and target have different snapshots'],_extra=extra
endif else self->log,['Source and target have identical snapshots'],_extra=extra,1

return
end

;-----------------------------------------------------------------------------
;-- generalized file_search

pro mirror::file_search,_ref_extra=extra,dirs=dirs,files=files,err=err,$
 dcount=dcount,fcount=fcount,cache=cache,clear_cache=clear_cache

err=''
files_requested=arg_present(files)
dirs_requested=arg_present(dirs)

if ~files_requested && ~dirs_requested then begin
 err='No files or directories requested'
 self->log,err,_extra=extra,/error
 return
endif

files='' & dirs='' & fcount=0L & dcount=0L

dir=self.target
if is_blank(dir) then begin
 err='Target search directory not entered'
 self->log,err,_extra=extra,/error
 return
endif

sdir=local_name(dir)

if ~file_test(sdir,/directory,_extra=extra) then return

;-- empty caches if requested 

empty_list=list('',0L)
if keyword_set(clear_cache) then begin
 self.file_cache[sdir]=empty_list
 self.dir_cache[sdir]=empty_list
 return
endif
 
caller=get_caller()

if files_requested then item='files' else item='directories'
self->log,caller+' requesting '+item,_extra=extra,1

;-- check caches if requested

if keyword_set(cache) then begin
 if self.file_cache->haskey(sdir) && self.dir_cache->haskey(sdir) then begin
  self->log,caller+' restoring '+item+' from cache using key value: '+sdir,_extra=extra,1
  
  if files_requested then begin
   files=(self.file_cache[sdir])[0]
   fcount=(self.file_cache[sdir])[1]
  endif
  if dirs_requested then begin
   dirs=(self.dir_cache[sdir])[0]
   dcount=(self.dir_cache[sdir])[1]
  endif
  return
 endif else self->log,caller+' skipping cache with no key value: '+sdir,_extra=extra,1
endif
  
;-- initialize caches

self.file_cache[sdir]=empty_list
self.dir_cache[sdir]=empty_list

;-- first list everything

self->log,caller+' calling FILE_SEARCH on '+sdir,_extra=extra,1
path=concat_dir(sdir,'*')

listing=file_search(path,count=count,/fully_qualify,/match_initial_dot,/nosort)

if count eq 0 then return

;-- separate files and directories

chk=file_test(listing,/directory)
dirs_index=where(chk,dcount,complement=files_index,ncomplement=fcount)

case 1 of
 dcount eq 0: begin dirs='' & files=temporary(listing) & end
 dcount eq count: begin files='' & dirs=temporary(listing) & end
 else: begin dirs=listing[dirs_index] & files=listing[files_index] & end
endcase

files=self->snap_remove(files,count=fcount)

;-- update caches

self.file_cache[sdir]=empty_list
self.dir_cache[sdir]=empty_list

if fcount gt 0 then begin
 if files_requested then $
  self.file_cache[sdir]=list(files,fcount) else $
   self.file_cache[sdir]=list(temporary(files),fcount)
endif
 
if dcount gt 0 then begin
 if dirs_requested then $
  self.dir_cache[sdir]=list(dirs,dcount) else $
   self.dir_cache[sdir]=list(temporary(dirs),dcount)
endif

return & end

;-------------------------------------------------------------
;-- get snapshot of source

pro mirror::snap_url,listing,_ref_extra=extra,count=count

sock_list,self.source,listing,_extra=extra,/cache,/no_check
count=n_elements(listing)

return & end

;-----------------------------------------------------------
;-- get snapshot of target

pro mirror::snap_dir,listing,_ref_extra=extra,count=count

count=0 & listing='' 

self->file_search,files=files,fcount=count,_extra=extra

if count eq 0 then return
 
err=''
info=file_info(files)
sizes=info.size
times=info.mtime

if stregex(get_caller(),'compare',/fold,/bool) then label='Computing ' else label='Updating '
self->log,label+'snapshot: '+self->snap_file(),_extra=extra,1

listing=trim2(files)+'|'+trim2(times)+'|'+trim2(sizes)

return & end

;---------------------------------------------------------------
pro mirror::snap_save,err=err,_ref_extra=extra

err=''

save=self.new_snapshot || ~self->snap_have()
if ~save then return

source=self.source & target=self.target
if is_blank(source) || is_blank(target) then return

;-- update latest source and target snapshots

sfile=self->snap_file()

self->snap_url,snap_source_sav,err=err,_extra=extra
if is_string(err) then return

self->snap_dir,snap_target_sav,err=err,_extra=extra,cache=0
if is_string(err) then return

save,file=sfile,snap_source_sav,snap_target_sav
self.new_snapshot=0b

self->log,'Saved new snapshot: '+sfile,_extra=extra

return & end
;----------------------------------------------------------------
;-- delete defunct directories

pro mirror::del_dir,dir,_ref_extra=extra,err=err

err=''

if ~self.do_deletes || self.keep_directories then return

chk=where(dir ne '',ocount)
if (ocount eq 0) then return

for i=0,ocount-1 do begin
 err=''
 old=local_name(dir[chk[i]])
 if self.keep_links && is_link(old) then continue
 if self->ignore(old) then continue
 file_delete2,old,/recursive,err=err,/disable
 if is_blank(err) then self->log,'Deleted target directory: '+old,_extra=extra else $
  self->log,err,_extra=extra,/error
endfor

return & end

;--------------------------------------------------------------------------------
;-- skip ignored item

function mirror::ignore,item

if is_blank(self.local_ignore) || is_blank(item) then return,0b

titem=self->convert(item)

return,stregex(titem,self.local_ignore,/bool)

end

;---------------------------------------------------------------------------------
;-- create new directories

pro mirror::mk_dir,dir,_ref_extra=extra

chk=where(dir ne '',ncount)
if (ncount eq 0) then return
odir=local_name(self.target)

for i=0,ncount-1 do begin
 new=local_name(dir[chk[i]])
 err=''
 mk_dir,new,err=err,_extra=extra,/disable
 if is_blank(err) then self->log,'Created directory: '+new,_extra=extra else $
  self->log,err,_extra=extra,/error
endfor

return & end

;--------------------------------------------------------------------
;-- delete defunct files

pro mirror::del_file,file,_ref_extra=extra

if ~self.do_deletes then return
 
chk=where(file ne '',ocount)
if (ocount eq 0) then return
for i=0,ocount-1 do begin
 old=local_name(file[chk[i]])
 err=''
 
 if self.keep_links && is_link(old) then continue
 if self->ignore(old) then continue
 
 file_delete2,old,err=err,/disable  
 if is_blank(err) then begin
  self->log,'Deleted target file: '+old,_extra=extra 
  self.new_snapshot=1b
 endif else begin
  self->log,err,_extra=extra,/error
 endelse
endfor
 
return
end

;--------------------------------------------------------------------
;-- compare files/directories on source and target

; Keywords:     
; OLD = files/directories in target that are not on source
; NEW = files/directories on source that are not on target
; DIFF = files on target that differ from source (in size & time)
; ULIST = updated list of files/directories on target after removing OLD and adding NEW

pro mirror::compare,_ref_extra=extra,err=err

err=''

;-- search files/directories

self->search,_extra=extra,err=err
if is_string(err) then return

;-- filter selected/excluded/ignored directories/files

self->filter,_extra=extra,err=err
if is_string(err) then return

;-- find differences

self->difference,_extra=extra,err=err

return & end

;---------------------------------------------------------------------------
;-- search for file/directories on source and target

pro mirror::search,_ref_extra=extra,err=err
err=''

if is_blank(self.target) then begin
 err='Missing target name'
 self->log,err,_extra=extra,/error
 return
endif

if is_blank(self.source) then begin
 err='Missing source name'
 self->log,err,_extra=extra,/error
 return
endif

self->set,tdirs='',tfiles='',sdirs='',sfiles=''

;-- Extract source patterns 

if self.do_directory then begin
 item='directories' & space=' '
endif else begin
 item='files' & space=''
endelse
self->log,['Searching for '+item+' in: '+self.target],_extra=extra 

self->search_url,out,_extra=extra,err=err,count=count
if is_string(err) then return
if self.do_directory then *self.sdirs=temporary(out) else *self.sfiles=temporary(out)

self->search_dir,out,_extra=extra,err=err,count=count,/cache
if is_string(err) then return
if self.do_directory then *self.tdirs=temporary(out) else *self.tfiles=temporary(out)

return & end

;--------------------------------------------------------------------
;-- check if variable is a URL

function mirror::is_url,var

if is_blank(var) || (n_elements(var) ne 1) then return,0b

return,stregex(var,'^http',/bool)

end

;---------------------------------------------------------------------
;-- search directory

pro mirror::search_dir,out,count=count,_ref_extra=extra

if self.do_directory then $
 self->file_search,dirs=out,dcount=count,_extra=extra else $
  self->file_search,files=out,fcount=count,_extra=extra

return & end

;--------------------------------------------------------------------
;-- search URL

pro mirror::search_url,out,count=count,_ref_extra=extra,err=err
err='' & count=0l & out=''

sock_search,self.source,out,_extra=extra,err=err,count=count,/no_check,$
 directory=self.do_directory,/cache 

if is_string(err) then self->log,err,_extra=extra,/error
if count eq 0 then out=''

return & end

;-----------------------------------------------------------------------------------
;-- filter directories & files

pro mirror::filter,_ref_extra=extra,err=err 

err=''
direct=self.do_directory
if direct then item='directories' else item='files'

;-- remove ignored target patterns

if is_string(self.local_ignore) then begin
 scount=self->scount()
 if (scount gt 0) then begin
  if direct then snames=self->strip_url(*self.sdirs) else snames=file_basename(*self.sfiles)
  out=str_remove(snames,self.local_ignore,_extra=extra,/regex,index=index,count=count)
  if count lt scount then begin
   case 1 of
    direct:if count gt 0 then *self.sdirs=(*self.sdirs)[index] else *self.sdirs=''
    else: if count gt 0 then *self.sfiles=(*self.sfiles)[index] else *self.sfiles=''
   endcase
  endif
 endif

 tcount=self->tcount()
 if (tcount gt 0) then begin
  if direct then tnames=self->convert(*self.tdirs) else tnames=file_basename(*self.tfiles) 
  out=str_remove(tnames,self.local_ignore,_extra=extra,rcount=rcount,rindex=rindex,/regex,$
                 count=count,index=index)
  
  if rcount gt 0 then begin
   self->log,'Following '+item+' will be ignored: ',_extra=extra
   if direct then self->log,(*self.tdirs)[rindex],_extra=extra else self->log,(*self.tfiles)[rindex],_extra=extra
  endif

  if count lt tcount then begin
   case 1 of
    direct:if count gt 0 then *self.tdirs=(*self.tdirs)[index] else *self.tdirs=''
    else: if count gt 0 then *self.tfiles=(*self.tfiles)[index] else *self.tfiles=''
   endcase
  endif
 endif
 
endif

;-- remove excluded source patterns 

if is_string(self.exclude_patt) then begin
 scount=self->scount()
 if scount gt 0 then begin
  if direct then snames=self->strip_url(*self.sdirs) else snames=file_basename(*self.sfiles)
  out=str_remove(snames,self.exclude_patt,_extra=extra,/regex,count=count,index=index,rcount=rcount,rindex=rindex)
  if direct then item='directories' else item='files'
  if rcount gt 0 then begin
   self->log,'Following '+item+' will be excluded: ',_extra=extra
   if direct then self->log,(*self.sdirs)[rindex],_extra=extra else self->log,(*self.sfiles)[rindex],_extra=extra
  endif
  if count lt scount then begin
   case 1 of
    direct: if count gt 0 then *self.sdirs=(*self.sdirs)[index] else *self.sdirs=''
	else: if count gt 0 then *self.sfiles=(*self.sfiles)[index] else *self.sfiles=''
   endcase
  endif
 endif
endif

return
end

;--------------------------------------------------------------
function mirror::convert,items

return,str_repc(items,'\','/')

end

;--------------------------------------------------------------
function mirror::strip_url,names

if ~isa(names,/string) then return,''
if ~self->is_url(self.source) || is_blank(self.site) then return,names

len=strlen(self.site)
slens=max(strlen(names))
snames=strmid(names,len,slens)
return,snames
end

;--------------------------------------------------------------
function mirror::old

return,self->ptr_value(self.old)

end

;--------------------------------------------------------------
function mirror::new

return,self->ptr_value(self.new)

end

;--------------------------------------------------------------
function mirror::diff

return,self->ptr_value(self.diff)

end

;--------------------------------------------------------------
function mirror::ulist

return,self->ptr_value(self.ulist)

end

;---------------------------------------------------------------
function mirror::tfiles

return,self->ptr_value(self.tfiles)

end
;---------------------------------------------------------------

function mirror::sfiles
 
return,self->ptr_value(self.sfiles)

end

;---------------------------------------------------------------
function mirror::tdirs

return,self->ptr_value(self.tdirs)

end

;---------------------------------------------------------------
function mirror::sdirs
 
return,self->ptr_value(self.sdirs)

end

;-----------------------------------------------------------------
function mirror::ptr_value,ptr

if ptr_valid(ptr) then return,*ptr else return,''

end

;-----------------------------------------------------------------
;-- number of search results on source

function mirror::scount

if self.do_directory then chk=where(*self.sdirs ne '',count) else chk=where(*self.sfiles ne '', count)

return,count

end

;-----------------------------------------------------------------
; number of search results on target

function mirror::tcount

if self.do_directory then chk=where(*self.tdirs ne '',count) else chk=where(*self.tfiles ne '',count)

return,count

end

;-------------------------------------------------------------------
;-- return source search results

function mirror::source

if self.do_directory then return,self->sdirs() else return,self->sfiles()
end

;-------------------------------------------------------------------
;-- return target search results

function mirror::target

if self.do_directory then return,self->tdirs() else return,self->tfiles()
end

;--------------------------------------------------------------------
function mirror::ncount

chk=where(*self.new ne '',ncount)
return,ncount
end

;-------------------------------------------------------------------
function mirror::ocount

chk=where(*self.old ne '',ocount)
return,ocount
end

;------------------------------------------------------------------
function mirror::dcount

chk=where(*self.diff ne '',dcount)
return,dcount
end

;------------------------------------------------------------------
function mirror::ucount

chk=where(*self.ulist ne '',ucount)
return,ucount
end

;--------------------------------------------------------------------
;-- find differences between source and target 

pro mirror::difference,_ref_extra=extra,err=err

err=''
diff=''

self->set,old='',new='',diff=diff

direct=self.do_directory

;-- look for new/defunct directories

if direct then begin
 ulist=''
 self->set,ulist=ulist
 tcount=self->tcount()
 scount=self->scount()
 case 1 of
  (tcount eq 0) && (scount eq 0): do_nothing=1
  (tcount eq 0) && (scount gt 0): *self.new=*self.sdirs 
  (tcount gt 0) && (scount eq 0): *self.old=*self.tdirs 
  else: begin
   tbout=file_basename(*self.tdirs) & sbout=file_basename(*self.sdirs)
   oindex=rem_elem(tbout,sbout,ocount)
   if ocount gt 0 then *self.old=(*self.tdirs)[oindex]
   nindex=rem_elem(sbout,tbout,ncount)
   if ncount gt 0 then *self.new=(*self.sdirs)[nindex] 
  end
 endcase
 
 if tcount gt 0 then begin
  ulist=*self.tdirs
  ocount=self->ocount()
  if (ocount gt 0) then ulist=str_remove(*self.tdirs,*self.old)
 endif

 ncount=self->ncount()
 if (ncount gt 0) then ulist=[ulist,concat_dir(self.target,file_basename(*self.new))]
 chk=where(ulist ne '',ucount)
 if ucount gt 0 then begin
  if ucount lt n_elements(ulist) then ulist=ulist[chk]
  if ucount eq 1 then ulist=ulist[0]
 endif
 
 self->set,ulist=ulist
endif

;-- look for new/defunct/modified files

if ~direct then begin
 tcount=self->tcount()
 scount=self->scount()
 case 1 of
  (tcount eq 0) && (scount eq 0): do_nothing=1
  (tcount eq 0) && (scount gt 0): *self.new=*self.sfiles
  (tcount gt 0) && (scount eq 0): *self.old=*self.tfiles
  else: begin
   tbout=file_basename(*self.tfiles) & sbout=file_basename(*self.sfiles)
   oindex=rem_elem(tbout,sbout,ocount)
   if ocount gt 0 then *self.old=(*self.tfiles)[oindex]
   nindex=rem_elem(sbout,tbout,ncount)
   if ncount gt 0 then *self.new=(*self.sfiles)[nindex]
  
 ;-- filter files matching GET_PATT
 
   if is_string(self.get_patt) then begin
    dcount=0L
    if scount gt 0 then chk=where(stregex(sbout,self.get_patt,/bool),dcount)
	if dcount gt 0 then *self.diff=(*self.sfiles)[chk] else $
	 self->log,'No files matching pattern: '+self.get_patt,_extra=extra
    return
   endif
   
 ;-- if forcing an update, then no need to check for file differences      

   ready=0b
   if self.force && ready then begin
    self->search_url,out,count=count
    self->set,diff=out
    self->log,'Forcing update from: '+self.source,_extra=extra 
    return
   endif
   
;-- only check files that have changed in saved snapshots

   if ~self.no_snapshot && self->snap_have() then begin
    stime=file_time(self->snap_file())
   ; self->log,'Checking last snapshot taken at '+stime+' in: '+self.target,_extra=extra,1
    self->snap_compare,diff,_extra=extra,err=err
	
    if is_blank(err) then begin
     *self.diff=temporary(diff)
     return
    endif 
	
   endif
   
;-- check all source/target file for differences
      
   self->log,'Checking times/sizes of files in: '+self.target,_extra=extra
   for i=0l,scount-1 do begin
    self->log,'Checking: '+sbout[i]+'...',1,_extra=extra
    chk=where(sbout[i] eq tbout,ccount)
    k=chk[0]
    if ccount eq 0 then continue
    ssize=self->file((*self.sfiles)[i],time=stime,err=err,_extra=extra)
    if is_string(err) then continue
    tsize=self->file((*self.tfiles)[k],time=ttime,err=err,_extra=extra)
	if is_string(err) then continue
    ssame=(tsize eq ssize)
    tdiff=abs((ttime-stime))
    tsame=tdiff eq 0.
    
    if ~ssame || ~tsame then begin
     if diff[0] eq '' then diff=(*self.sfiles)[i] else diff=[temporary(diff),(*self.sfiles)[i]]
    endif
	
   endfor
   
   *self.diff=temporary(diff)
   dcount=self->dcount()
  end
 endcase

endif
 
return & end

;--------------------------------------------------------------------------
;-- get file size and time attributes 

function mirror::file,file,err=err,time=time,_ref_extra=extra

err=''
time=0d
if is_blank(file) then return,0L

;-- file is remote URL

if self->is_url(file) then begin
 rfile=self->encode(file)
 rsize=sock_size(rfile,date=rdate,err=err,_extra=extra)
 if is_blank(err) && is_blank(rdate) then err='Missing timestamp - '+rfile 
 if is_string(err) then begin
  self->log,err,_extra=extra,/error
  time=0d & rsize=0L
 endif else time=anytim(rdate) 
 return,rsize
endif

;-- else it's a regular file

stc=file_info(file)
lsize=long(stc.size)
mtime=stc.mtime
ldate=systim(0,mtime)
time=anytim(ldate)

return,lsize
end

;------------------------------------------------------------------------

function mirror::no_changes

ncount=self->ncount()
ocount=self->ocount()
dcount=self->dcount()

return,(ncount eq 0) && (ocount eq 0) && (dcount eq 0)
end

;-------------------------------------------------------------------------
;-- output summary of changes

pro mirror::changes,_ref_extra=extra

ncount=self->ncount()
ocount=self->ocount()
dcount=self->dcount()
type=self->type()

if (ncount eq 0) && (ocount eq 0) && (dcount eq 0) then begin
 self->log,'No '+type+' changes in: '+self.target,_extra=extra,1
 return
endif

if ocount gt 0 then begin
 pecho=1b
 if pecho then begin
  for i=0,ocount-1 do begin
   lchk=is_link( (*self.old)[i])
   if lchk then dtype=type+' (link)' else dtype=type
   self->log,'Non-matching target '+dtype+': '+(*self.old)[i],_extra=extra
  endfor
 endif
endif

if ncount gt 0 then begin
 item=concat_dir(self.target,file_basename(*self.new))
 for i=0,ncount-1 do self->log,'Missing target '+type+': '+item[i],_extra=extra
endif

dcount=self->dcount()
if dcount gt 0 then begin
 if type eq 'file' then item=concat_dir(self.target,file_basename(*self.diff)) else item=*self.diff
 if self.force then mess='Requested target ' else mess='Modified target '
 for i=0,dcount-1 do begin
  if stregex(file_basename((*self.diff)[i]),self.get_patt,/bool) then mess='Matching target ' else mess='Modified target '
  self->log,mess+type+': '+item[i],_extra=extra
 endfor
endif

return & end

;-----------------------------------------------------------------------------------
;-- encode special characters

function mirror::encode,file

if is_blank(file) then return,''
bname=file_basename(file)
ename=ascii_encode(bname)
efile=file
if ename ne bname then efile=str_replace(file,bname,ename)
return,efile
end

;--------------------------------------------------------------------------
;-- download files

pro  mirror::copy,files,err=err,_ref_extra=extra

err=''

chk=where(files ne '',count) 
if count eq 0 then return
odir=self.target

for i=0,count-1 do begin
 sfile=files[chk[i]]
 item=file_basename(sfile)
 skip=concat_dir(odir,item)
 if self->ignore(skip) then continue
 rfile=self->encode(sfile)
 
 sock_get,rfile,out=odir,local=local,/disable,err=err,_extra=extra,/no_dir_check,status=status,keep_newer=self.get_newer,no_check=self.force
 stats=[0,1,2,4]
 mstats=['Download failed:','Downloaded target file:','Download skipped (source file identical):','Download skipped (target file newer):']+' '+concat_dir(self.target,item)
 mout=''
 schk=where(status eq stats,scount)
 if scount gt 0 then mout=mstats[schk[0]]
 
 if is_string(err) || (schk[0] eq 1) then self.new_snapshot=1b
 
 self->log,mout,_extra=extra
 if is_blank(err) then begin
  alocal=ascii_decode(local)
  if alocal ne local then file_rename,local,alocal,err=err,_extra=extra,/disable
 endif

 if is_string(err) then begin
  self->log,err,_extra=extra,/error
 endif
endfor

return
end

;----------------------------------------------------------------------
;-- set properties

pro mirror::set,target=target,source=source,do_directory=do_directory,$
                tdirs=tdirs,sdirs=sdirs,tfiles=tfiles,sfiles=sfiles,log=log,$
                err=err,local_ignore=local_ignore,directory_only=directory_only,$
                get_patt=get_patt,do_deletes=do_deletes,force=force,no_snapshot=no_snapshot,$
                keep_directories=keep_directories,update_log=update_log,keep_links=keep_links,get_newer=get_newer,$
                exclude_patt=exclude_patt,new=new,old=old,diff=diff,ulist=ulist,$
				recurse=recurse
          
err=''
if isa(source,/string) then begin
 if is_blank(source) then begin
  err='Source cannot be blank'
  self->log,err,_extra=extra,/error
  return
 endif
 if self->is_url(source) then begin
  source=str_replace(source,'\','/')
  chk=have_network(source,location=location,/full_path,err=err,interval=3600.)
  if ~chk then begin
   if is_blank(err) then err='Source unreachable'
   self->log,err,_extra=extra,/error
   self->log,'Check source value',_extra=extra,/error 
   if is_string(err) || ~chk then return
  endif
  if is_string(location) then self.source=location else self.source=source
  url=url_parse(self.source)
  self.site=url.scheme+'://'+url.host
 endif else begin
  err='Source must be a valid URL'
  self->log,err,_extra=extra,/error
  return
 endelse
endif

if isa(target,/string) then begin
 if is_blank(target) then begin
  err='Target cannot be blank'
  self->log,err,_extra=extra,/error
  return
 endif
 if self->is_url(target) then begin
  err='Target cannot be a URL'
  self->log,err,_extra=extra,/error
  return
 endif
 self.target=local_name(target)
endif

if is_number(do_directory) then self.do_directory=do_directory
if isa(tfiles,/string) then *self.tfiles=tfiles
if isa(sfiles,/string) then *self.sfiles=sfiles
if isa(tdirs,/string) then *self.tdirs=tdirs
if isa(sdirs,/string) then *self.sdirs=sdirs
if isa(new,/string) then *self.new=new
if isa(old,/string) then *self.old=old
if isa(diff,/string) then *self.diff=diff
if isa(ulist,/string) then *self.ulist=ulist
 
if is_string(log,/blank) then *self.log=log

if is_string(local_ignore,/blank) then self.local_ignore=self->unify(local_ignore)
if is_string(get_patt,/blank) then self.get_patt=self->unify(get_patt)
if is_string(exclude_patt,/blank) then self.exclude_patt=self->unify(exclude_patt)

if is_number(do_deletes) then self.do_deletes=do_deletes 
if is_number(get_newer) then self.get_newer=get_newer
if is_number(force) then self.force=force 
if is_number(recurse) then self.recurse=recurse

if is_number(keep_links) then self.keep_links=keep_links
if is_number(no_snapshot) then self.no_snapshot=no_snapshot 
if is_number(keep_directories) then self.keep_directories=keep_directories 
if is_number(directory_only) then self.directory_only=directory_only

if is_string(update_log,/blank) then begin
 if is_blank(update_log) then self.update_log='' else begin
  odir=file_dirname(update_log)
  if (is_blank(odir) || odir eq '.') then odir=curdir()
  if ~file_test(odir,/directory) then begin
   err='Output directory for log file does not exist: '+odir
   self->log,err,_extra=extra,/error
   self.update_log=''
   return
  endif
  if ~file_test(odir,/directory,/write) then begin
   err='Directory for log file does not have write access: '+odir
   self->log,err,_extra=extra,/error
   self.update_log=''
   return
  endif
  self.update_log=concat_dir(odir,file_basename(update_log))
 endelse
endif
return
end

;----------------------------------------------------------------------------
;-- wrapper around STR_LOCAL

function mirror::unify,item

if is_blank(item) then return,''
eitem=str_escape(item,only='.')
nitem=str_local(eitem,/unix)

return,nitem

end
;----------------------------------------------------------------------------
;-- update results log

pro mirror::log,input,level,_ref_extra=extra,verbose=verbose,error=error,$
                             previous=previous
if is_blank(input) then return
if keyword_set(error) then begin
 caller=get_caller(prev_caller=prev_caller)
 if keyword_set(previous) then ocaller=prev_caller else ocaller=caller
 output=ocaller+': '+input
 overbose=1b
endif else begin
 output=input
 overbose=keyword_set(verbose)
endelse

str_log,*self.log,output,level,_extra=extra,verbose=overbose

return & end

;-----------------------------------------------------------------------------
;-- get results log


function mirror::get_log

return,*(self.log)

end

;-------------------------------------------------------------------
;-- reset properties

pro mirror::reset

;self->log,'Resetting..',/verb
*self.sfiles=''
*self.tfiles=''
*self.sdirs=''
*self.tdirs=''
*self.diff=''
*self.new=''
*self.old=''
*self.ulist=''

return & end

;--------------------------------------------------------------------
;-- return search type

function mirror::type,plural=plural

if keyword_set(plural) then begin
 if self.do_directory then return,'directories' else return,'files'
endif

if self.do_directory then return,'directory' else return,'file'

end
;--------------------------------------------------------------------
;-- read mirror package file

pro mirror::read,file,ndata,_ref_extra=extra,err=err,count=count

count=0
ndata=''
err=''
if is_blank(file) then begin
 err='Blank or invalid package file name'
 self->log,err,_extra=extra,/error
 return
endif

if ~file_test(file,/reg) then begin
 err='Package file not found: '+file
 self->log,err,_extra=extra,/error
 return
endif

delvarx,ndata,buff
data=rd_tfile(file)
data=strtrim(data,2)
chk=stregex(data,'^package',/bool,/fold)
packages=where(chk,count)
if count eq 0 then begin
 err='No packages in file: '+file
 self->log,err,_extra=extra,/error
 return
endif

nd=n_elements(data)
for i=0,count-1 do begin
 p1=packages[i]
 if (i+1) lt count then p2=packages[i+1]-1 else p2=nd-1 
 buff=data[p1:p2]
 chk=where(strpos(buff,'#') ne 0,hcount)
 if (hcount gt 0) && (hcount lt n_elements(buff)) then buff=buff[chk] 
 boost_array,ndata,buff
endfor

return
end

;----------------------------------------------------------------------------
;-- extract keywords from package file data

function mirror::parse,pdata,tag,_ref_extra=extra

value=''
if is_blank(pdata) then return,''
if is_blank(tag) then return,''

regex=' *'+strtrim(tag,2)+' *= *(.+)'
out=stregex(pdata,regex,/ext,/sub,_extra=extra,/fold)

out=strtrim(out,2)
chk=where(out[1,*] ne '',count)
if count gt 0 then value=out[1,chk[count-1]]

value=strtrim(value,2)

return,value

end

;----------------------------------------------------------------
;-- run mirror in a thread

pro mirror::thread,package,_ref_extra=extra

thread,'self->mirror',file_expand_path(package),_extra=extra

return
end

;-----------------------------------------------------------------
;-- run mirror from package file

pro mirror::execute,package,_extra=extra,err=err

err=''
self->read,package,ndata,err=err,count=count
if is_string(err) || (count eq 0) then return

for i=0,count-1 do begin

 err=''
 self->set,log=''
 pdata=ndata[*,i]
 site=self->parse(pdata,'site')
 remote_dir=self->parse(pdata,'remote_dir')
 local_dir=local_name(self->parse(pdata,'local_dir'))
 ipackage=self->parse(pdata,'package')
 comment=self->parse(pdata,'comment')

;-- determine source and target

 if is_blank(site) || is_blank(remote_dir) || is_blank(local_dir) then begin
  if is_blank(site) then self->log,'Missing remote site name',_extra=extra,/error
  if is_blank(remote_dir) then self->log,'Missing source directory name',_extra=extra,/error
  if is_blank(local_dir) then self->log,'Missing target name',_extra=extra,/error
  err='Skipping invalid package: '+ipackage
  self->log,err,_extra=extra,/error
  continue
 endif

 if is_string(ipackage) then begin
  lab='Processing package: '+ipackage
  slab=strlen(lab)
  plab=strpad('-',slab,fill='-')
  self->log,[' ',lab,plab],_extra=extra
 endif
 
 if ~self->is_url(site) then site='https://'+site
 source=site+remote_dir
 target=local_dir

 self->set,source=source,target=target,err=err
 if is_string(err) then continue

;-- parse package keywords

 son='^yes$|^true$'
 soff='no$|^false$'
 
 do_deletes=1b
 item=self->parse(pdata,'do_deletes')
 if stregex(item,son,/bool,/fold) then do_deletes=1b
 if stregex(item,soff,/bool,/fold) then do_deletes=0b
 
 force=0b
 item=self->parse(pdata,'force')
 if stregex(item,son,/bool,/fold) then force=1b
 if stregex(item,soff,/bool,/fold) then force=0b
 
 get_newer=0b
 item=self->parse(pdata,'get_newer') 
 if stregex(item,son,/bool,/fold) then get_newer=1b
 if stregex(item,soff,/bool,/fold) then get_newer=0b

 exclude_patt=self->parse(pdata,'exclude_patt')
 get_patt=self->parse(pdata,'get_patt')
 local_ignore=self->parse(pdata,'local_ignore')
 
 update_log=self->parse(pdata,'update_log')
 
 self->mirror,_extra=extra,do_deletes=do_deletes,force=force,update_log=update_log,$
  exclude_patt=exclude_patt,/append,get_patt=get_patt,$
  local_ignore=local_ignore,get_newer=get_newer,err=err

endfor

return & end

;--------------------------------------------------------------------------
pro mirror::cleanup

error=0
catch,error
if (error ne 0) then begin
 err=err_state()
 catch,/cancel
 message,/reset
 mprint,err
 return
endif

self->log,['','Cleaning up...'],/verbose
ptr_free,self.tdirs,self.sdirs,self.sfiles,self.tfiles,self.log,$
 self.new,self.old,self.diff,self.ulist
obj_destroy,self.file_cache
obj_destroy,self.dir_cache
obj_destroy,self.hash
         
return
end

;------------------------------------------------------------------
pro mirror::help

a="||Example uses:||;-- create mirror object instance||IDL> m=mirror()                ||;-- mirror SSW gen tree to user directory||;-- first define source and target directories||IDL> source='https://sohowww.nascom.nasa.gov/solarsoft/gen/idl'|IDL> target='~/solarsoft/gen/idl||;-- load them into mirror object||IDL> m->set,source=source,target=target||;-- compare top-level directories and files||IDL> m->mirror,/verb        ||;-- compare top- and sub-level directories and files recursively||IDL> m->mirror,/verb||;-- run/execute mirror||IDL> m->mirror,/run,/verb|"

b=strsplit(a,'|',/extrac,/preserve)

print,transpose(b)

return & end

;------------------------------------------------------------------

pro mirror__define                                                                                   
                                                                                                  
void={mirror, $                                                                                       
     source:'',$         ;-- source URL to mirror from                     
     target:'',$         ;-- target directory to mirror to
     do_directory:0b,$
     tdirs:ptr_new(), $
     sdirs:ptr_new(), $
     sfiles:ptr_new(),$
     tfiles:ptr_new(),$
     new:ptr_new(),$
     old:ptr_new(),$
     diff:ptr_new(),$ 
     ulist:ptr_new(),$
     log:ptr_new(),$
     local_ignore:'',$
     get_patt:'',$
     exclude_patt:'',$
     do_deletes:0b,$
     force:0b,$
     no_snapshot:0b,$
     keep_directories:0b,$
     keep_links:0b,$
	 get_newer:0b,$
     update_log:'',$
     recurse:0b,$
     site:'',$
     file_cache:hash(),$
     dir_cache:hash(),$
	 new_snapshot:0b,$
	 hash:hash(),$
	 directory_only:0b,$
     inherits dotprop,inherits gen }

return                                                                                            
end      
