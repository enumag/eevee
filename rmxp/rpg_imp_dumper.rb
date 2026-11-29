class RPGImperativeDumper < RPGDumper
  def dump_ruby(object, level = 0)
    case object
    when RPG::Map
      return map(object, level)
    when RPG::CommonEvent
      return common_event(object, level) + "\n"
    when Array
      return array(object, level)
    when Hash
      return hash(object, level)
    when NilClass
      return indent(level) + "nil,\n"
    when RPG::Actor
      return actor(object, level)
    when RPG::Armor
      return armor(object, level)
    when RPG::Class
      return rpg_class(object, level)
    when RPG::Enemy
      return enemy(object, level)
    when RPG::Item
      return item(object, level)
    when RPG::Skill
      return skill(object, level)
    when RPG::State
      return state(object, level)
    when RPG::Troop
      return troop(object, level)
    when RPG::Weapon
      return weapon(object, level)
    when RPG::Tileset
      return "\n" + tileset(object, level) + "\n"
    when RPG::Animation
      return "\n" + animation(object, level) + "\n"
    when RPG::System
      return system(object, level)
    else
      puts object.class
    end
  end

  def array(array, level)
    value = ""
    array.each_with_index do |object, key|
      next if key == 0 && object.nil?
      value += dump_ruby(object, level)
    end
    value = value[1..] if value[0] == "\n"
    return value
  end

  def hash(array, level)
    value = ""
    array.each do |key, object|
      raise "unexpected hash key #{key.class}" unless key.is_a?(Integer)
      raise "unexpected hash object #{object.class}" unless object.is_a?(RPG::MapInfo)
      value += indent(level) + mapinfo(key, object, level)
    end
    return value
  end

  def mapinfo(id, mapinfo, level)
    parts = []
    parts.push "id: " + id.inspect
    parts.push "parent: " + mapinfo.parent_id.inspect if mapinfo.parent_id != 0
    parts.push "name: " + mapinfo.name.inspect if mapinfo.name != ""
    parts.push "order: " + mapinfo.order.inspect if mapinfo.order != 0
    parts.push "expanded: " + mapinfo.expanded.inspect if mapinfo.expanded != false
    parts.push "scroll_x: " + mapinfo.scroll_x.inspect if mapinfo.scroll_x != 0
    parts.push "scroll_y: " + mapinfo.scroll_y.inspect if mapinfo.scroll_y != 0
    return command_spaced_simple("mapinfo", level, *parts)
  end

  def command_array(commands, level)
    value = " {\n"
    value += command_list(commands, level + 1)
    value += indent(level) + "}\n"
    return value
  end

  def page_route(page, level)
    return "" if objects_equal?(page.move_route, DEFAULT_ROUTE) || page.move_type != RPGFactory::EVENT_MOVE_TYPE_INVERSE[:custom]
    return indent(level + 1) + "move_route: " + route(page.move_route, level + 1) + ",\n"
  end

  def route(route, level)
    value = "route {\n"
    value += format_move_route(route, level)
    return value
  end

  def common_event(event, level)
    value = indent(level) + "common_event(\n"
    value += indent(level + 1) + "id: " + event.id.inspect + ",\n" if event.id != 0
    value += indent(level + 1) + "name: " + event.name.inspect + ",\n" if event.name != ""
    value += indent(level + 1) + "trigger: " + RPGFactory::COMMON_EVENT_TRIGGER[event.trigger].inspect + ",\n" if event.trigger != 0
    value += indent(level + 1) + "switch: " + switch(event.switch_id) + ",\n" if event.trigger != 0
    value += indent(level) + ")"

    commands = event.list.clone
    last = commands.pop
    raise "unexpected last event command" unless objects_equal?(last, DEFAULT_COMMAND)
    if event.list.count > 1
      value += command_array(commands, level)
    else
      value += "\n"
    end
    return value
  end

  def map(map, level)
    names = []
    map_id = @name[3..].to_i
    while map_id != 0
      names.push @maps[map_id].name + " (" + map_id.to_s + ")"
      map_id = @maps[map_id].parent_id
    end

    value = ""
    i = 0
    names.reverse.each do |name|
      value += "# " + indent(i) + name + "\n"
      i += 1
    end

    value += indent(level) + "map(\n"
    value += indent(level + 1) + "tileset: " + map.tileset_id.inspect + ",\n" if map.tileset_id != 1
    value += indent(level + 1) + "autoplay_bgm: " + map.autoplay_bgm.inspect + ",\n" if map.autoplay_bgm != false
    value += indent(level + 1) + "bgm: " + audio(map.bgm) + ",\n" unless objects_equal?(map.bgm, DEFAULT_AUDIO)
    value += indent(level + 1) + "autoplay_bgs: " + map.autoplay_bgs.inspect + ",\n" if map.autoplay_bgs != false
    value += indent(level + 1) + "bgs: " + audio(map.bgs) + ",\n" unless objects_equal?(map.bgs, DEFAULT_BGS)
    raise "non-empty map encounter_list" if map.encounter_list != []
    value += indent(level + 1) + "encounter_step: " + map.encounter_step.inspect + ",\n" if map.encounter_step != 30
    value += indent(level) + ") {\n"
    map.events.each do |key, event|
      value += event(event, level + 1) + "\n"
    end
    value += indent(level + 1) + table(map.data, level + 1, mode: :map, digits: 4) + "\n"
    value += indent(level) + "}\n"
    return value
  end

  def event(event, level)
    value = indent(level) + "event("
    value += "id: " + event.id.inspect + ", "
    value += "name: " + event.name.inspect + ", "
    value += "x: " + event.x.inspect + ", "
    value += "y: " + event.y.inspect + ")"

    if event.pages.count > 1 || ! objects_equal?(event.pages[0], DEFAULT_PAGE)
      value += " {"

      event.pages.each_with_index do |page, i|
        value += "\n" + indent(level + 1) + page(page, level + 1)
      end

      value += indent(level) + "}\n"
    else
      value += "\n"
    end

    return value
  end

  def page(page, level)
    return "page\n" if objects_equal?(page, DEFAULT_PAGE)

    value = ""

    unless objects_equal?(page.condition, DEFAULT_CONDITION)
      value += indent(level + 1) + "switch1: " + switch(page.condition.switch1_id) + ",\n" if page.condition.switch1_valid
      value += indent(level + 1) + "switch2: " + switch(page.condition.switch2_id) + ",\n" if page.condition.switch2_valid
      value += indent(level + 1) + "variable: " + variable(page.condition.variable_id) + " >= " + page.condition.variable_value.inspect + ",\n" if page.condition.variable_valid
      value += indent(level + 1) + "self_switch: " + page.condition.self_switch_ch.inspect + ",\n" if page.condition.self_switch_valid
    end

    value += indent(level + 1) + "graphic: " + graphic(page.graphic, level + 1) + ",\n" unless objects_equal?(page.graphic, DEFAULT_GRAPHIC)
    value += indent(level + 1) + "move_type: " + RPGFactory::EVENT_MOVE_TYPE[page.move_type].inspect + ",\n" if page.move_type != 0
    value += indent(level + 1) + "move_speed: " + page.move_speed.inspect + ",\n" if page.move_speed != 3
    value += indent(level + 1) + "move_frequency: " + page.move_frequency.inspect + ",\n" if page.move_frequency != 3
    value += page_route(page, level)
    value += indent(level + 1) + "move_animation: " + page.walk_anime.inspect + ",\n" if page.walk_anime != true
    value += indent(level + 1) + "stop_animation: " + page.step_anime.inspect + ",\n" if page.step_anime != false
    value += indent(level + 1) + "direction_fix: " + page.direction_fix.inspect + ",\n" if page.direction_fix != false
    value += indent(level + 1) + "through: " + page.through.inspect + ",\n" if page.through != false
    value += indent(level + 1) + "always_on_top: " + page.always_on_top.inspect + ",\n" if page.always_on_top != false
    value += indent(level + 1) + "trigger: " + RPGFactory::EVENT_TRIGGER[page.trigger].inspect + ",\n" if page.trigger != 0

    value = value == "" ? "page" : "page(\n" + value + indent(level) + ")"

    commands = page.list.clone
    last = commands.pop
    raise "unexpected last event command" unless objects_equal?(last, DEFAULT_COMMAND)
    if page.list.count > 1
      value += command_array(commands, level)
    else
      value += "\n"
    end

    return value
  end

  # nesting reduction isn't relevant for imperative syntax
  def command_list(commands, level, nesting_reduction = false)
    commands.pop if !commands.empty? && commands[-1].code == 0

    choices_stack = []
    start_level = level
    value = ""
    i = 0
    while i < commands.count
      command = commands[i]
      case command.code

      # Flow control commands
      when 0 # block end
        level -= 1
        value += indent(level) + "}\n"
        # Band-aid for a rare case of two code 0 commands.
        parts = collect(commands, i + 1, 0)
        i += parts.count
      when 404 # show choices end
        current_choices, current_cancellation, _ = choices_stack[-1]
        if current_cancellation != 5 && current_cancellation > current_choices.count
          current_choices.push("")
          value += command_when(current_cancellation - 1, true, current_cancellation, current_choices, level)
        end
        level -= 1
        value += indent(level) + "}\n"
        choices_stack.pop
      when 412, 413, 604 # branch end, loop end, battle end
        # no-op
      when 102 # show choices
        choices_stack.push([command.parameters[0], command.parameters[1], level])
        value += command_show_choices(command, level)
        level += 1
      when 402 # show choices - when
        empty = commands[i + 1].code == 0
        current_choices, current_cancellation, _ = choices_stack[-1]
        raise "unexpected command parameters" if command.parameters.count != 2
        value += command_when(command.parameters[0], empty, current_cancellation, current_choices, level)
        level += 1 unless empty
        i += 1 if empty
      when 403 # show choices - when cancel
        empty = commands[i + 1].code == 0
        value += command_when_cancel(command, empty, level)
        level += 1 unless empty
        i += 1 if empty
      when 111 # if
        empty = commands[i + 1].code == 0
        value += command_condition(command, empty, level)
        level += 1 unless empty
        i += 1 if empty
      when 112 # loop
        empty = commands[i + 1].code == 0
        value += command_loop(command, empty, level)
        level += 1 unless empty
        i += 1 if empty
      when 411 # else
        empty = commands[i + 1].code == 0
        value.chomp! # hehe eto blep
        value += ".else {"
        value += "}" if empty
        value += "\n"
        level += 1 unless empty
        i += 1 if empty
      # Control flow battle commands
      when 301
        empty = commands[i + 1].code == 0
        value += command_battle(command, level)
        level += 1 unless empty
        i += 1 if empty
      when 601
        empty = commands[i + 1].code == 0
        value += command_battle_win(command, empty, level)
        level += 1 unless empty
        i += 1 if empty
      when 602
        empty = commands[i + 1].code == 0
        value += command_battle_escape(command, empty, level)
        level += 1 unless empty
        i += 1 if empty
      when 603
        empty = commands[i + 1].code == 0
        value += command_battle_lose(command, empty, level)
        level += 1 unless empty
        i += 1 if empty

      # Command groups
      when 101 # text
        parts = collect(commands, i + 1, 401)
        i += parts.count
        parts.unshift(command)
        # Special case for simple choices
        if parts.size == 1 && commands.size > i + 1 && commands[i + 1].code == 102
          choices_stack.push([commands[i + 1].parameters[0], commands[i + 1].parameters[1], level])
          value += command_show_choices(commands[i + 1], level, text: parts[0].parameters[0])
          level += 1
          i += 1
        else
          value += command_text(parts, level)
        end
      when 108 # comment
        parts = collect(commands, i + 1, 408)
        i += parts.count
        parts.unshift(command)
        value += command_comment(parts, level)
      when 355 # script
        parts = collect(commands, i + 1, 655)
        i += parts.count
        parts.unshift(command)
        value += command_script(parts, level)
      when 209 # move route
        parts = collect(commands, i + 1, 509)
        i += parts.count
        next_wait = commands.size > i + 1 && commands[i + 1].code == 210
        value += command_move_route(command, next_wait, level)
        i += 1 if next_wait

      # Other commands
      when 103 # input number
        value += command_input_number(command, level)
      when 104 # change text options
        value += command_change_text_options(command, level)
      when 105 # button input processing
        value += command_button_input_processing(command, level)
      when 106 # wait
        value += command_simple("wait", 1, command, level)
      when 113 # break loop
        value += command_simple("break_loop", 0, command, level)
      when 115 # break loop
        value += command_simple("exit_event_processing", 0, command, level)
      when 116 # erase event
        value += command_simple("erase_event", 0, command, level)
      when 117 # call common event
        value += command_simple("call_common_event", 1, command, level)
      when 118 # label
        value += command_simple("label", 1, command, level)
      when 119 # jump to label
        value += command_simple("jump_label", 1, command, level)
      when 121 # control switches
        value += command_switch(command, level)
      when 122 # control variables
        value += command_variable(command, level)
      when 123 # control self switch
        value += command_self_switch(command, level)
      when 124 # control timer
        value += command_timer(command, level)
      when 125 # change gold
        value += command_change_gold(command, level)
      when 131 # change windowskin
        value += command_simple("change_windowskin", 1, command, level)
      when 134 # change save access
        value += command_access("change_save_access", command, level)
      when 135 # change menu access
        value += command_access("change_menu_access", command, level)
      when 136 # change encounter
        value += command_access("change_encounter", command, level)
      when 201 # transfer player
        value += command_transfer_player(command, level)
      when 202 # set event location
        value += command_event_location(command, level)
      when 203 # scroll map
        value += command_scroll_map(command, level)
      when 204 # change map settings
        value += command_change_map_settings(command, level)
      when 205 # change for color tone
        value += command_change_fog_tone(command, level)
      when 206 # change for opacity
        value += command_change_fog_opacity(command, level)
      when 207 # show animation
        value += command_show_animation(command, level)
      when 208 # change transparent flag
        value += command_change_transparent_flag(command, level)
      when 210 # wait for move's completion
        value += command_simple("wait_completion", 0, command, level)
      when 221 # prepare for transition
        value += command_simple("prepare_transition", 0, command, level)
      when 222 # execute transition
        value += command_simple("execute_transition", 1, command, level)
      when 223 # change screen color tone
        value += command_change_tone(command, level)
      when 224 # screen flash
        value += command_screen_flash(command, level)
      when 225 # screen shake
        value += command_screen_shake(command, level)
      when 231 # show picture
        value += command_show_picture(command, level)
      when 232 # move picture
        value += command_move_picture(command, level)
      when 233 # rotate picture
        value += command_rotate_picture(command, level)
      when 234 # change picture tone
        value += command_change_picture_tone(command, level)
      when 235 # erase picture
        value += command_erase_picture(command, level)
      when 236 # set weather effects
        value += command_weather_effect(command, level)
      when 132 # change battle bgm
        value += command_audio("battle_bgm", command, level)
      when 133 # change battle me
        value += command_audio("battle_me", command, level)
      when 241 # play bgm
        value += command_audio("play_bgm", command, level)
      when 245 # play bgs
        value += command_audio("play_bgs", command, level)
      when 249 # play me
        value += command_audio("play_me", command, level)
      when 250 # play se
        value += command_audio("play_se", command, level)
      when 251 # stop se
        value += command_simple("stop_se", 0, command, level)
      when 242 # fade out bgm
        value += command_fade_out_bgm(command, level)
      when 246 # fade out bgs
        value += command_fade_out_bgs(command, level)
      when 314 # recover all
        value += command_simple("recover_all", 1, command, level)
      when 351 # call menu screen
        value += command_simple("call_menu_screen", 0, command, level)
      when 352 # call save screen
        value += command_simple("call_save_screen", 0, command, level)
      when 353 # game over
        value += command_simple("game_over", 0, command, level)
      when 354 # title screen
        value += command_simple("title_screen", 0, command, level)
      when 247 # memorize bgm bgs
        value += command_simple("memorize_bgm_bgs", 0, command, level)
      when 248 # restore bgm bgs
        value += command_simple("restore_bgm_bgs", 0, command, level)

      # Unknown command
      else
        value += command(command, level)
      end
      i += 1
    end
    if level > start_level
      (level - start_level).times do
        level -= 1
        value += indent(level) + "}\n"
      end
    end
    return value
  end

  def character(id)
    return "player" if id == -1
    return "this" if id == 0
    return "event[" + id.to_s + "]"
  end

  def command_indented_simple(command, parts, level)
    command = command + " " unless parts.empty?
    spacer = ",\n" + indent(level) + " " * command.length
    value = indent(level) + command
    value += parts.join(spacer)
    value += "\n"
    return value
  end

  def command_spaced_simple(command, level, *parts)
    value = indent(level) + command
    value += " " unless parts.empty?
    value += parts.join(", ")
    value += "\n"
    return value
  end

  def command_simple(function, count, command, level)
    raise "unexpected command parameters" if command.parameters.count != count
    value = indent(level) + function
    unless count == 0
      value += " "
      (0...count).each do |i|
        value += ", " unless i == 0
        value += command.parameters[i].inspect
      end
    end
    value += "\n"
    return value
  end

  def command_text(commands, level)
    return command_indented_simple(
      "text",
      commands.map { |command|
        raise "unexpected command parameters" if command.parameters.count != 1
        next command.parameters[0].inspect
      },
      level,
    )
  end

  def command_comment(commands, level)
    return command_indented_simple(
      "comment",
      commands.map { |command|
        raise "unexpected command parameters" if command.parameters.count != 1
        next command.parameters[0].inspect
      },
      level,
    )
  end

  def command_script(commands, level)
    return command_indented_simple(
      "script",
      commands.map { |command|
        raise "unexpected command parameters" if command.parameters.count != 1
        next command.parameters[0].inspect
      },
      level,
    )
  end

  def command_show_animation(command, level)
    raise "unexpected command parameters" if command.parameters.count != 2
    return command_spaced_simple(
      character(command.parameters[0]) + ".animation",
      level,
      "anim(" + command.parameters[1].inspect + ")",
    )
  end

  def command_transfer_player(command, level)
    raise "unexpected command parameters" if command.parameters.count != 6
    parts = []
    if command.parameters[0] == 0
      parts << "map: " + command.parameters[1].inspect
      parts << "x: " + command.parameters[2].inspect
      parts << "y: " + command.parameters[3].inspect
    else
      parts << "map: " + variable(command.parameters[1])
      parts << "x: " + variable(command.parameters[2])
      parts << "y: " + variable(command.parameters[3])
    end
    parts << "direction: " + RPGFactory::DIRECTION[command.parameters[4]].inspect
    parts << "fading: " + (command.parameters[5] == 0 ? 'true' : 'false')
    return command_spaced_simple("transfer_player", level, *parts)
  end

  def command_event_location(command, level)
    raise "unexpected command parameters" if command.parameters.count != 5
    char = character(command.parameters[0])
    function = "set_location"
    parts = []
    if command.parameters[1] == 0
      parts << "x: " + command.parameters[2].inspect
      parts << "y: " + command.parameters[3].inspect
    elsif command.parameters[1] == 1
      parts << "x: " + variable(command.parameters[2])
      parts << "y: " + variable(command.parameters[3])
    else
      function = "swap_location"
      parts << "target: " + character(command.parameters[2])
    end
    parts << "direction: " + RPGFactory::DIRECTION[command.parameters[4]].inspect
    return command_spaced_simple(char + "." + function, level, *parts)
  end

  def command_switch(command, level)
    raise "unexpected command parameters" if command.parameters.count != 3
    value = indent(level)
    if command.parameters[0] == command.parameters[1]
      value += switch(command.parameters[0])
    else
      value += switch(command.parameters[0]..command.parameters[1])
    end
    value += " = " + RPGFactory::SWITCH_VALUE[command.parameters[2]].inspect
    value += "\n"
    return value
  end

  def command_variable(command, level)
    value = indent(level)
    if command.parameters[0] == command.parameters[1]
      value += variable(command.parameters[0])
    else
      value += variable(command.parameters[0]..command.parameters[1])
    end
    value += " " + RPGFactory::OPERATION[command.parameters[2]] + " "

    case command.parameters[3]
    when 0
      value += command.parameters[4].inspect
    when 1
      value += variable(command.parameters[4])
    when 2
      value += command.parameters[4].inspect + ".." + command.parameters[5].inspect
    when 3
      value += "item" + command.parameters[4..].inspect
    when 4
      value += "actor" + command.parameters[4..].inspect
    when 5
      value += "enemy" + command.parameters[4..].inspect
    when 6
      property = RPGFactory::CHARACTER_PROPERTY[command.parameters[5]].to_s
      property = property.gsub("map_", "")
      value += character(command.parameters[4]) + "." + property
    when 7
      property = RPGFactory::OTHER_PROPERTY[command.parameters[4]].to_s
      property = "player.gold" if property == "gold"
      value += property
    end

    value += "\n"
    return value
  end

  def command_self_switch(command, level)
    raise "unexpected command parameters" if command.parameters.count != 2
    value = indent(level) + "self_switch[" + command.parameters[0].inspect + "] "
    value += "= " + RPGFactory::SWITCH_VALUE[command.parameters[1]].inspect
    value += "\n"
    return value
  end

  def command_change_gold(command, level)
    raise "unexpected command parameters" if command.parameters.count != 3
    value = indent(level) + "player.gold "
    value += RPGFactory::GOLD_OPERATION[command.parameters[0]] + " "

    case command.parameters[1]
    when 0
      value += command.parameters[2].inspect
    when 1
      value += variable(command.parameters[2])
    end

    value += "\n"
    return value
  end

  def command(command, level)
    value = indent(level) + "command(" + command.code.inspect
    command.parameters.each do |parameter|
      value += ", " + parameter.inspect
    end
    value += ")\n"
    return value
  end

  def move_imp(move, level)
    case move.code
    when 14 then return "jump x: " + move.parameters[0].inspect + ", y: " + move.parameters[1].inspect
    when 15 then return "wait " + move.parameters[0].inspect
    when 27 then return switch(move.parameters[0]) + " = :ON"
    when 28 then return switch(move.parameters[0]) + " = :OFF"
    when 29 then return "change_speed " + move.parameters[0].inspect
    when 30 then return "change_frequency " + move.parameters[0].inspect
    when 31 then return "move_animation"
    when 32 then return "move_animation false"
    when 33 then return "stop_animation"
    when 34 then return "stop_animation false"
    when 35 then return "direction_fix"
    when 36 then return "direction_fix false"
    when 37 then return "through"
    when 38 then return "through false"
    when 39 then return "always_on_top"
    when 40 then return "always_on_top false"
    when 41
      parameters = []
      parameters.append "name: " + move.parameters[0].inspect if move.parameters[0] != ""
      parameters.append "hue: " + move.parameters[1].inspect if move.parameters[1] != 0
      parameters.append "direction: " + RPGFactory::DIRECTION[move.parameters[2]].inspect if move.parameters[2] != 2
      parameters.append "pattern: " + move.parameters[3].inspect if move.parameters[3] != 0
      return "remove_graphic" if parameters == []
      return "change_graphic " + parameters.join(", ")
    when 42 then return "change_opacity " + move.parameters[0].inspect
    when 43 then return "change_blending " + RPGFactory::BLENDING[move.parameters[0]].inspect
    when 44 then return "play_se " + audio(move.parameters[0])
    when 45 then return "script " + move.parameters[0].inspect
    else self.move(move, level)
    end
  end

  def command_condition(command, empty, level)
    value = indent(level) + "branch("
    type = RPGFactory::CONDITION_TYPE[command.parameters[0]]

    case type
    when :switch
      raise "unexpected command parameters" if command.parameters.count != 3
      value += switch(command.parameters[1]) + " == "
      value += RPGFactory::SWITCH_VALUE[command.parameters[2]].inspect
    when :variable
      raise "unexpected command parameters" if command.parameters.count != 5
      value += variable(command.parameters[1]) + " "
      value += RPGFactory::COMPARISON[command.parameters[4]] + " "
      if command.parameters[2] == 0
        value += command.parameters[3].inspect
      else
        value += variable(command.parameters[3])
      end
    when :self_switch
      raise "unexpected command parameters" if command.parameters.count != 3
      value += "self_switch[" + command.parameters[1].inspect + "] == "
      value += RPGFactory::SWITCH_VALUE[command.parameters[2]].inspect
    when :timer
      raise "unexpected command parameters" if command.parameters.count != 3
      value += "timer "
      value += RPGFactory::SIMPLE_COMPARISON[command.parameters[2]] + " "
      value += command.parameters[1].inspect
    when :character
      raise "unexpected command parameters" if command.parameters.count != 3
      value += character(command.parameters[1]) + ", "
      value += RPGFactory::DIRECTION[command.parameters[2]].inspect
    when :gold
      raise "unexpected command parameters" if command.parameters.count != 3
      value += "player.gold "
      value += RPGFactory::SIMPLE_COMPARISON[command.parameters[2]] + " "
      value += command.parameters[1].inspect
    when :button
      raise "unexpected command parameters" if command.parameters.count != 2
      value += RPGFactory::BUTTON[command.parameters[1]].inspect
    when :script
      raise "unexpected command parameters" if command.parameters.count != 2
      value += command.parameters[1].inspect
    else
      raise "unexpected condition type " + type.to_s
    end

    value += ") {"
    if empty
      value += "}"
    end
    value += "\n"

    return value
  end

  def command_loop(command, empty, level)
    raise "unexpected command parameters" if command.parameters.count != 0
    value = indent(level) + "loop {"
    if empty
      value += "}"
    end
    value += "\n"
    return value
  end

  def command_show_choices(command, level, text: nil)
    value = indent(level) + "show_choices"
    if text
      value += "(" + text.inspect + ") {\n"
    else
      value += " {\n"
    end
    return value
  end

  def command_when(choice, empty, current_cancellation, current_choices, level)
    choice_type = "choice"
    choice_type = "default_choice" if choice + 1 == current_cancellation

    value = indent(level) + choice_type + "(" + current_choices[choice].inspect + ") {"
    value += "}" if empty
    value += "\n"
    return value
  end

  def command_when_cancel(command, empty, level)
    raise "unexpected command parameters" if command.parameters.count != 0
    value = indent(level) + "when_cancel {"
    value += "}" if empty
    value += "\n"
    return value
  end

  def command_battle(command, level)
    value = indent(level) + "battle"
    unless command.parameters.empty?
      value += "(" + command.parameters.map(&:inspect).join(", ") + ")"
    end
    value += " {"
    return value
  end

  def command_battle_win(command, empty, level)
    raise "unexpected command parameters" if command.parameters.count != 0
    value = indent(level + 1) + "when_win {\n"
    return value
  end

  def command_battle_escape(command, empty, level)
    raise "unexpected command parameters" if command.parameters.count != 0
    value = indent(level + 1) + "when_escape {\n"
    return value
  end

  def command_battle_lose(command, empty, level)
    raise "unexpected command parameters" if command.parameters.count != 0
    value = indent(level + 1) + "when_lose {\n"
    return value
  end

  def command_move_route(command, next_wait, level)
    raise "unexpected command parameters" if command.parameters.count != 2
    route = command.parameters[1]
    value = indent(level) + character(command.parameters[0]) + ".route {"
    if route.list.empty? && !route.repeat && !route.skippable
      value += "}"
      value += ".wait" if next_wait
      value += "\n"
      return value
    end

    value += "\n"
    value += format_move_route(route, level)
    value += ".wait" if next_wait
    value += "\n"
    return value
  end

  def format_move_route(route, level)
    value = ""
    value += indent(level + 1) + "repeat\n" if route.repeat
    value += indent(level + 1) + "skippable\n" if route.skippable
    last = route.list.pop
    raise "unexpected last route command" unless objects_equal?(last, DEFAULT_MOVE)
    route.list.each do |move|
      value += indent(level + 1) + move_imp(move, level + 1) + "\n"
    end
    value += indent(level) + "}"
    return value
  end

  def command_change_map_settings(command, level)
    if command.parameters[0] == 0
      raise "unexpected command parameters" if command.parameters.count != 3
      return command_parameterized_simple(
        "change_panorama",
        level,
        graphic: command.parameters[1],
        hue: command.parameters[2],
      )
    elsif command.parameters[0] == 1
      raise "unexpected command parameters" if command.parameters.count != 8
      return command_parameterized_simple(
        "change_fog",
        level,
        graphic: command.parameters[1],
        hue: command.parameters[2],
        opacity: command.parameters[3],
        blending: RPGFactory::BLENDING[command.parameters[4]] || :normal,
        zoom: command.parameters[5],
        sx: command.parameters[6] != 0 ? command.parameters[6] : nil,
        sy: command.parameters[7] != 0 ? command.parameters[7] : nil,
      )
    else
      raise "unexpected command parameters" if command.parameters.count != 2
      return command_parameterized_simple("change_battleback", level, graphic: command.parameters[1])
    end
  end

  def command_show_picture(command, level)
    raise "unexpected command parameters" if command.parameters.count != 10
    parts = []
    parts << "number: " + command.parameters[0].inspect
    parts << "graphic: " + command.parameters[1].inspect
    parts << "origin: " + RPGFactory::ORIGIN[command.parameters[2]].inspect
    if command.parameters[3] == 0
      parts << "x: " + command.parameters[4].inspect
      parts << "y: " + command.parameters[5].inspect
    else
      parts << "x: " + variable(command.parameters[4])
      parts << "y: " + variable(command.parameters[5])
    end
    parts << "zoom_x: " + command.parameters[6].inspect if command.parameters[6] != 100
    parts << "zoom_y: " + command.parameters[7].inspect if command.parameters[7] != 100
    parts << "opacity: " + command.parameters[8].inspect if command.parameters[8] != 255
    parts << "blending: " + RPGFactory::BLENDING[command.parameters[9]].inspect
    return command_spaced_simple("show_picture", level, *parts)
  end

  def command_move_picture(command, level)
    raise "unexpected command parameters" if command.parameters.count != 10
    parts = []
    parts << "number: " + command.parameters[0].inspect
    parts << "frames: " + command.parameters[1].inspect
    parts << "origin: " + RPGFactory::ORIGIN[command.parameters[2]].inspect
    if command.parameters[3] == 0
      parts << "x: " + command.parameters[4].inspect if command.parameters[4] != 0
      parts << "y: " + command.parameters[5].inspect if command.parameters[5] != 0
    else
      parts << "x: " + variable(command.parameters[4])
      parts << "y: " + variable(command.parameters[5])
    end
    parts << "zoom_x: " + command.parameters[6].inspect if command.parameters[6] != 100
    parts << "zoom_y: " + command.parameters[7].inspect if command.parameters[7] != 100
    parts << "opacity: " + command.parameters[8].inspect if command.parameters[8] != 255
    parts << "blending: " + RPGFactory::BLENDING[command.parameters[9]].inspect
    return command_spaced_simple("move_picture", level, *parts)
  end

  def command_change_transparent_flag(command, level)
    raise "unexpected command parameters" if command.parameters.count != 1
    value = indent(level) + "change_transparent_flag "
    value += RPGFactory::TRANSPARENT_FLAG[command.parameters[0]].inspect
    value += "\n"
    return value
  end

  def command_access(function, command, level)
    raise "unexpected command parameters" if command.parameters.count != 1
    value = indent(level) + function + " "
    value += RPGFactory::ACCESS[command.parameters[0]].inspect
    value += "\n"
    return value
  end

  def variable(id)
    return "v[" + id.inspect + "]"
  end

  def switch(id)
    return "s[" + id.inspect + "]"
  end
end
