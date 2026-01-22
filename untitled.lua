--load file, view waveform, select slice range, slice file within range into x slices

fileselect = require 'fileselect'

starts={}

rates={0.13, 0.16,	0.17,	0.19,	0.21,	0.22,	0.25,	0.25,	0.31,	0.33,	0.38,	0.41,	0.42,	0.44,	0.50,	0.55,	0.58,	0.63,	0.66,	0.67,	0.75,	0.83,	0.88,	1.00,	1.25,	1.33,	1.50,	1.67,	1.75,	2.00,	2.50,	2.67,	3.00,	3.33,	3.50,	3.75,	4.00,	4.50,	5.00,	5.25,	5.33,	6.00,	6.66,	7.00,	8.00}

file_length=1
file_name=""

range_start=0
range_length=0
wave_start=0
enc_zoom=1
zoom_factor=0
wave_length=0
position=1

shift=0

k1_down=0
k2_down=0
k3_down=0

function load_file(file)
  softcut.buffer_clear_region(1,-1)
  if file ~= "cancel" then
    file_name=file
    print(file_name)
    local ch, samples = audio.file_info(file)
    file_length = samples/48000
    softcut.buffer_read_mono(file,0,1,-1,1,1)
  
    params:set("range start",0)
    params:set("range length",file_length)
    
    wave_start=0
    enc_zoom=1
    wave_length=file_length
    
    update_content(1,0,file_length,128)
    
  end
end

--POSITION POLL
function update_position(i,pos)
  position = pos
  screen_dirty=true
end

-- WAVEFORMS
local interval = 0
waveform_samples = {}
scale = 30

function on_render(ch, start, i, s)
  waveform_samples = s
  interval = i
  screen_dirty=true
end

function update_content(buffer,winstart,winlength,samples)
  softcut.render_buffer(buffer, winstart, winlength, 128)
end
--/ WAVEFORMS



function init()
  softcut.buffer_clear()
  
  for i=1,1 do
    softcut.enable(i,1)
    softcut.buffer(i,i)
    softcut.level(1,1.0)
    softcut.loop(i,1)
    softcut.position(i,0)
    softcut.rate(i,1.0)
    softcut.play(1,1)
    softcut.fade_time(1,0.01)
  end
  
  for i=1,127 do
    starts[i]=0
  end
  
  params:add_binary("load","load","momentary") 
  params:set_action("load", function(x) fileselect.enter(_path.dust.."audio",load_file) end)
  
  params:add_binary("play","play","toggle")
  params:set_action("play", function(x) softcut.play(1,x) softcut.position(1,params:get("current start")) end)
  
  params:add_option("rate","rate",rates,24)
  params:set_action("rate",function(x) refresh_rate() end)
  
  params:add_binary("reverse","reverse","toggle")
  params:set_action("reverse", function(x) refresh_rate() end)
  
  params:add_control("current start","current start",controlspec.new(0,300,"lin",0.01,0,"s",0.01,false))
  params:set_action("current start",function(x) update_loop() screen_dirty=true end)
 
  params:add_control("current length","current length",controlspec.new(0,300,"lin",0.01,1,"s",0.01,false))
  params:set_action("current length",function(x) update_loop() screen_dirty=true end)
  
  params:add_control("range start","range start",controlspec.new(0,300,"lin",0.01,0,"s",0.01,false))
  params:set_action("range start",function(x) update_loop() screen_dirty=true end)
 
  params:add_control("range length","range length",controlspec.new(0,300,"lin",0.01,1,"s",0.01,false))
  params:set_action("range length",function(x) update_loop() screen_dirty=true end)
  
  params:add_number("slice","slice",1,127,1)
  params:set_action("slice",function(x) params:set("current start",starts[x]) update_currents() end)
  
  params:add_number("slices", "slices",1,127,16)
  params:set_action("slices",function(x) generate_starts(x) end)

  params:add_binary("export","export","momentary") 
  params:set_action("export", function(x) if x==1 then export_file() end end)
  
  params:add_binary("trim","trim","momentary") 
  params:set_action("trim", function(x) if x==1 then trim_file() end end)
  
  params:add_binary("norm","norm","momentary") 
  params:set_action("norm", function(x) if x==1 then norm_file() end end)
  

  softcut.event_render(on_render)
  
  softcut.phase_quant(1,0.05)
  softcut.event_phase(update_position)
  softcut.poll_start_phase()
  
  --clock.run(grid_redraw_clock)
  --grid_dirty=true
  
  clock.run(screen_redraw_clock)
  screen_dirty=true

  
end

function screen_redraw_clock()
  while true do
    clock.sleep(1/15)
    if screen_dirty then
      redraw()
      screen_dirty=false
    end
  end
end
--[[
function grid_redraw_clock() -- our grid redraw clock
  while true do -- while it's running...
    clock.sleep(1/30) -- refresh at 30fps.
    if grid_dirty then -- if a redraw is needed...
      grid_redraw() -- redraw...
      grid_dirty = false -- then redraw is no longer needed.
    end
  end
end
]]--

function refresh_rate()
  local direction=1
  if params:get("reverse")==1 then
    direction=-1
  end
  
  softcut.rate(1,rates[params:get("rate")]*direction)
end

function update_currents()
  params:set("current start",starts[params:get("slice")])
  --params:set("current length",starts[params:get("length preset")])
  
  grid_dirty=true
end

function update_loop()
  local x=params:get("current start")
  local y=params:get("current length")
  softcut.loop_start(1,x)
  softcut.loop_end(1,x+y)
end

function generate_starts(x)
  local y=params:get("range length")/x
  for i=1,x do
    starts[i]=((i-1)*y)+params:get("range start")
  end
  params:set("current length",y)
end

function export_file()
  local start=params:get("range start")
  local length=params:get("range length")
  local today=util.os_capture("date +%y%m%d")
  local file=_path.dust.."/audio/snappy/"..today.."_"..string.format("%04.0f",10000*math.random())..".wav"
  
  softcut.buffer_write_mono(file,start,length,1)
end

function trim_file()
  local start=params:get("range start")
  local length=params:get("range length")
  
  softcut.buffer_copy_mono(1,1,start,0,length,0,0,0)
  softcut.buffer_clear_region_channel(1,length,file_length-length,0,0)
  
  clock.run(half_sec_delay)
  
  file_length=length
  
  screen_dirty=true
end

function norm_file()
  --local normed_file=file_name.."_norm"
  util.os_capture("sox "..file_name.." "..file_name.." norm")
  clock.run(half_sec_delay)
  load_file(file_name)
  screen_dirty=true
end

function half_sec_delay()
  clock.sleep(0.5)
end

function key(n,z)
  
  if n==1 then
    k1_down=z
  end
  
  if n==2 then
    k2_down=z
  end
    --params:set("current start",wave_start+(wave_length*0.25))
  
  if n==3 and z==1 then
    --params:set("current end",wave_start+(wave_length*0.25))
  end
  screen_dirty=true
end

function enc(n,d)
  
  --was util.linexp(1,100,1,0.0001,enc_zoom)
  --0.01 is scaling factor, ie there are 100 knob turns per screen
  

    if n==1 then
      enc_zoom=util.clamp(enc_zoom+d,1,100)
      wave_length=util.linexp(1,100,file_length,0.001,enc_zoom)
      wave_start=util.clamp(params:get("range start")-(0.2*wave_length),0,file_length)
    end
    


    
  if n==2 then
      
      
      --increment current start
      params:set("range start",params:get("range start")+(d*0.01*wave_length))
      
      wave_start=util.clamp(params:get("range start")-(0.2*wave_length),0,file_length)
      
  end
  
  if n==3 then
      local x=params:get("range length")
      params:set("range length",x+(d*0.01*wave_length))
    end
  
  
  --print(wave_start.." "..enc_zoom.." "..wave_length)
  
  generate_starts(params:get("slices"))
  update_currents()
  update_content(1,wave_start,wave_length,samples)
  screen_dirty=true
end

function redraw()
  screen.clear()
  
    --draw waveform
    screen.level(2)
    local x_pos = 0
    for i,s in ipairs(waveform_samples) do
      local height = util.round(math.abs(s) * scale)
      screen.move(util.linlin(0,128,10,120,x_pos), 35 - height)
      screen.line_rel(0, 2 * height)
      screen.stroke()
      x_pos = x_pos + 1
    end
    
    --draw start line
    screen.level(15)
    local j=params:get("range start")
    
    screen.move(util.linlin(wave_start,wave_start+wave_length,10,120,j),1)
    screen.line_rel(3,0)
    screen.move_rel(-3,-1)
    screen.line_rel(0,63)
    screen.line_rel(3,0)
    screen.stroke()
      
    
    --draw end lines
    screen.level(15)
    local j=params:get("range start")+params:get("range length")
      if j>wave_start and j<=(wave_start+wave_length) then
        
        screen.move(util.linlin(wave_start,wave_start+wave_length,10,120,j),1)
        screen.line_rel(-3,0)
        screen.move_rel(3,-1)
        screen.line_rel(0,64)
        screen.line_rel(-3,0)
        screen.stroke()
      end
      
      
    --draw start markers
    local x=params:get("slices")
    
    screen.level(6)
    for i=2,x do --dont need to draw start marker
      y=starts[i]
      if y>wave_start and y<=(wave_start+wave_length) then
      
        screen.move(util.linlin(wave_start,wave_start+wave_length,10,120,y),1)
        screen.line_rel(0,64)
        screen.move_rel(0,-64)
        
        screen.font_face(1)
        screen.font_size(8)
        screen.move_rel(-6,8)
        screen.text(i)
       
        screen.stroke()
      end
    end
    
    --draw play line
    screen.level(6)
    if position>wave_start and position<(wave_start+wave_length) then
      screen.move(util.linlin(wave_start,wave_start+wave_length,10,120,position),0)

      screen.line_rel(0,64)
      screen.stroke()
    end
  screen.update()
end


--[[
g = grid.connect()

g.key = function(x,y,z)
  
  --set shift
  if x==1 and y==8 then
    print("shift")
    shift=z
  end
  
  --if shift not pressed then get params
  if shift==0 and y==1 and z==1 then
    params:set("current start",starts[x])
    params:set("start preset",x,1)
  end
  
  if shift==0 and y==3 and z==1 then
    params:set("current length",lengths[x])
    params:set("length preset",x,1)
  end
  
  
  --if shift pressed then store params
  if shift==1 and y==1 and z==1 then
    starts[x]=params:get("current start")
    params:set("start preset",x,1)
  end
  
  if shift==1 and y==3 and z==1 then
    lengths[x]=params:get("current length")
    params:set("length preset",x,1)
  end
  
  grid_dirty=true
  
end

function grid_redraw()
  
  g:all(0)
  
  --draw shift key
  g:led(1,8,4+shift*11)
  
  --draw all snapshots
  for i=1,16 do
    g:led(i,1,4)
    g:led(i,3,4)
  end
  
  --draw current snapshots
  g:led(params:get("start preset"),1,15)
  g:led(params:get("length preset"),3,15)
  
  g:refresh()
  
end

]]--