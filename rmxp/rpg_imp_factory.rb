class RPGImperativeFactory < RPGFactory
  def evaluate(file)
    script = File.read(file)
    return compile_context(Contexts::GlobalContext) do
      eval(script, nil, file)
    end
  end

  def create_context(context_class, *args, &block)
    context = context_class.new(self, *args)
    context.instance_exec(&block)
    return context
  end

  def compile_context(context_class, *args, &block)
    context = create_context(context_class, &block)
    return context.compile(*args)
  end

  def compile_list(instructions)
    list = []
    for instruction in instructions
      if instruction.is_a?(RPG::EventCommand) || instruction.is_a?(RPG::MoveCommand)
        list.push instruction
      elsif instruction.respond_to?("compile")
        list.push *instruction.compile
      end
    end
    return list
  end

  module Contexts
    module Context
      def unwrap(holder)
        if holder.is_a?(Range)
          return unwrap(holder.begin)..unwrap(holder.end)
        end
        return holder.event if holder.is_a?(Wrappers::EventProxy)
        return holder.key if holder.is_a?(Wrappers::HolderProxy)
        return holder
      end

      def v = Wrappers::Variables.new(self)
      def s = Wrappers::Switches.new(self)

      def color(red, green, blue, alpha = 0.0) = @factory.color(red, green, blue, alpha)
      def tone(red, green, blue, gray = 0.0) = @factory.tone(red, green, blue, gray)
      def audio(name: "", volume: 100, pitch: 100) = @factory.audio(name: name, volume: volume, pitch: pitch)
    end

    class GlobalContext
      include Context

      def initialize(factory)
        @value = [nil]
        @factory = factory
      end

      def compile
        return @value
      end

      # Commands

      def v = Wrappers::ArraySyntax.new
      def s = Wrappers::ArraySyntax.new

      def map(**args, &block)
        args[:events], args[:data] = @factory.compile_context(Contexts::MapContext, &block)
        @value = @factory.map(**args)
      end

      def common_event(**args, &block)
        args[:commands] = @factory.compile_context(Contexts::ExecutionContext, &block) unless block.nil?
        @value.push @factory.common_event(**args)
      end

      def system(**args)
        @value = @factory.system(**args)
      end

      def mapinfo(**args)
        id = args.delete(:id)
        info = @factory.mapinfo(**args)
        @value = {} unless @value.is_a?(Hash)
        @value[id] = info
      end

      def animation(**args) = @value.push @factory.animation(**args)
      def tileset(**args) = @value.push @factory.tileset(**args)

      def actor(**args) = @value.push @factory.actor(**args)
      def armor(**args) = @value.push @factory.armor(**args)
      def rpg_class(**args) = @value.push @factory.rpg_class(**args)
      def enemy(**args) = @value.push @factory.enemy(**args)
      def item(**args) = @value.push @factory.item(**args)
      def skill(**args) = @value.push @factory.skill(**args)
      def state(**args) = @value.push @factory.state(**args)
      def troop(**args) = @value.push @factory.troop(**args)
      def weapon(**args) = @value.push @factory.weapon(**args)

      def table(**args) = @factory.table(**args)
      def object(**args) = @factory.object(**args)
      def timing(**args) = @factory.timing(**args)
      def frame(*objects) = @factory.frame(*objects)
    end

    class MapContext
      def initialize(factory)
        @events = []
        @factory = factory
      end

      def compile
        return @events, @data
      end

      # Commands

      def event(id:, name:, x:, y:, &block)
        event = RPG::Event.new(x, y)
        event.id = id
        event.name = name
        event.pages = block.nil? ? [@factory.page()] : @factory.compile_context(Contexts::EventContext, &block)
        @events.push(event)
        return event
      end

      def table(x:, y:, z:, data: [])
        @data = @factory.table(x: x, y: y, z: z, data: data)
      end
    end

    class EventContext
      include Context

      def initialize(factory)
        @pages = []
        @factory = factory
      end

      def compile
        return @pages
      end

      # Commands

      def graphic(**args) = @factory.graphic(**args)

      def page(**args, &block)
        args[:commands] = @factory.compile_context(Contexts::ExecutionContext, &block) unless block.nil?
        args[:switch1] = unwrap(args[:switch1]) unless args[:switch1].nil?
        args[:switch2] = unwrap(args[:switch2]) unless args[:switch2].nil?
        unless args[:variable].nil?
          args[:at_least] = args[:variable][2]
          args[:variable] = unwrap(args[:variable][0])
        end
        args[:move_animation] = args[:move_animation] == :ON unless args[:move_animation].nil?
        args[:stop_animation] = args[:stop_animation] == :ON unless args[:stop_animation].nil?
        args[:direction_fix] = args[:direction_fix] == :ON unless args[:direction_fix].nil?
        args[:through] = args[:through] == :ON unless args[:through].nil?
        args[:always_on_top] = args[:always_on_top] == :ON unless args[:always_on_top].nil?
        @pages.push(@factory.page(**args))
      end

      def route(repeat: false, skippable: false, &block)
        route = @factory.compile_context(Contexts::MoveRouteContext, &block)
        return @factory.route(*route, repeat: repeat, skippable: skippable)
      end
    end

    class ExecutionContext
      include Context

      def initialize(factory)
        @insns = []
        @factory = factory
      end

      def compile
        return @factory.compile_list(@insns)
      end

      # Commands

      def any_variable?(*holders)
        return holders.any? { |it| it.is_a?(Wrappers::HolderProxy) }
      end

      def self_switch() = Wrappers::OwnSelfSwitches.new(self)

      def script(*parts) = @insns.push(*@factory.script(parts.join("\n")))
      def text(*parts) = @insns.push(*@factory.text(*parts))
      def comment(*parts) = @insns.push(*@factory.comment(*parts))

      def input_number(variable, digits:) = @insns.push(@factory.input_number(unwrap(variable), digits: digits))
      def change_text_options(position, window) = @insns.push(@factory.change_text_options(position, window))
      def button_input_processing(variable) = @insns.push(@factory.button_input_processing(unwrap(variable)))
      def wait(time) = @insns.push(@factory.wait(time))
      def wait_completion() = @insns.push(@factory.wait_completion)
      def exit_event_processing() = @insns.push(@factory.exit_event_processing)
      def erase_event() = @insns.push(@factory.erase_event)
      def call_common_event(id) = @insns.push(@factory.call_common_event(id))
      def label(name) = @insns.push(@factory.label(name))
      def jump_label(name) = @insns.push(@factory.jump_label(name))

      def battle_bgm(audio) = @insns.push(@factory.battle_bgm(audio))
      def battle_me(audio) = @insns.push(@factory.battle_me(audio))
      def play_bgm(audio) = @insns.push(@factory.play_bgm(audio))
      def play_bgs(audio) = @insns.push(@factory.play_bgs(audio))
      def play_me(audio) = @insns.push(@factory.play_me(audio))
      def play_se(audio) = @insns.push(@factory.play_se(audio))

      def stop_se() = @insns.push(@factory.stop_se)
      def fade_out_bgm(seconds:) = @insns.push(@factory.fade_out_bgm(seconds: seconds))
      def fade_out_bgs(seconds:) = @insns.push(@factory.fade_out_bgs(seconds: seconds))
      def change_tone(tone, frames:) = @insns.push(@factory.change_tone(tone, frames: frames))
      def change_fog_tone(tone, frames:) = @insns.push(@factory.change_fog_tone(tone, frames: frames))
      def change_fog_opacity(opacity:, frames:) = @insns.push(@factory.change_fog_opacity(opacity: opacity, frames: frames))
      def change_picture_tone(number:, tone:, frames:) = @insns.push(@factory.change_picture_tone(number: number, tone: tone, frames: frames))
      def screen_flash(color, frames:) = @insns.push(@factory.screen_flash(color, frames: frames))
      def screen_shake(power:, speed:, frames:) = @insns.push(@factory.screen_shake(power: power, speed: speed, frames: frames))

      def anim(id) = @factory.anim(id)
      def character(id) = @factory.character(id)

      def item() = Wrappers::Items.new(self)
      def actor() = Wrappers::Actors.new(self)
      def enemy() = Wrappers::Enemies.new(self)

      def map() = Wrappers::GlobalValue.new(:map)
      def party_members() = Wrappers::GlobalValue.new(:party_members)
      def steps() = Wrappers::GlobalValue.new(:steps)
      def play_time() = Wrappers::GlobalValue.new(:play_time)
      def timer() = Wrappers::TimerValue.new(:timer)
      def save_count() = Wrappers::GlobalValue.new(:save_count)

      def player() = Wrappers::PlayerEventProxy.new(self)
      def this() = Wrappers::OwnEventProxy.new(self)
      def event() = Wrappers::EventSourceProxy.new(self)

      def transfer_player(map:, x:, y:, direction:, fading:)
        if any_variable?(map, x, y)
          @insns.push(@factory.transfer_player_variables(map: unwrap(map), x: unwrap(x), y: unwrap(y), direction: direction, fading: fading))
        else
          @insns.push(@factory.transfer_player(map: map, x: x, y: y, direction: direction, fading: fading))
        end
      end

      def event_location(character, x:, y:, direction:)
        if any_variable?(x, y)
          @insns.push(@factory.event_location_variables(unwrap(character), x: unwrap(x), y: unwrap(y), direction: direction))
        else
          @insns.push(@factory.event_location(unwrap(character), x: x, y: y, direction: direction))
        end
      end

      def event_location_swap(character, target:, direction:) = @insns.push(@factory.event_location_swap(unwrap(character), target: unwrap(target), direction: direction))

      def branch(on, *args, &block)
        if on.is_a?(Array)
          args = on[1..]
          on = on[0]
        end

        params = {}
        if on.is_a?(Wrappers::Switch)
          params[:switch] = unwrap(on)
          params[:value] = args.empty? ? :ON : args[0]
        elsif on.is_a?(Wrappers::SelfSwitch)
          params[:self_switch] = unwrap(on)
          params[:value] = args.empty? ? :ON : args[0]
        elsif on.is_a?(Wrappers::Variable)
          operation = args[0]
          state = args[1]
          params[:variable] = unwrap(on)
          params[:operation] = operation
          if any_variable?(state)
            params[:other_variable] = unwrap(state)
          else
            params[:constant] = state
          end
        elsif on.is_a?(Wrappers::TimerValue)
          params[:timer] = args[1]
          params[:operation] = args[0]
        elsif on.is_a?(Wrappers::GoldValue)
          params[:gold] = args[1]
          params[:operation] = args[0]
        elsif on.is_a?(String)
          params[:script] = on
        elsif on.is_a?(Wrappers::EventProxy)
          params[:character] = unwrap(on)
          params[:facing] = args[0]
        elsif on.is_a?(Numeric) || on.is_a?(Symbol)
          params[:button] = on
        elsif on.is_a?(Hash)
          params[:type] = on[:type]
          params[:parameters] = on[:parameters]
        else
          raise "Invalid branch condition: #{on.class}"
        end

        context = @factory.create_context(BranchExecutionContext, params, &block)
        @insns.push(context)
        return context
      end

      def battle(*parameters, &block)
        @insns.push(@factory.compile_context(BattleContext, parameters, &block))
      end

      def loop(&block)
        @insns.push(*@factory.repeat(commands: @factory.compile_context(ExecutionContext, &block)))
      end

      def break_loop() = @insns.push(@factory.break_loop)

      def show_choices(text = nil, &block)
        @insns.push(@factory.text(text)) if text
        @insns.push(@factory.create_context(ChoiceContext, &block))
      end

      def set_move_route(character, repeat: false, skippable: false, &block)
        route = @factory.compile_context(MoveRouteContext, &block)
        @insns.push(*@factory.move_route(unwrap(character), *route, repeat: repeat, skippable: skippable))
      end

      def control_variables(variables, operator = "=", **args) = @insns.push(@factory.control_variables(unwrap(variables), operator, **args))
      def control_switches(switches, value) = @insns.push(@factory.control_switches(unwrap(switches), value))
      def control_self_switch(chr, value) = @insns.push(@factory.control_self_switch(chr, value))

      def change_gold(operator, value)
        if any_variable?(value)
          @insns.push(@factory.change_gold(operator, variable: unwrap(value)))
        else
          if operator == "+=" && value.negative?
            operator = "-="
            value = value.abs
          end
          @insns.push(@factory.change_gold(operator, constant: value))
        end
      end

      def scroll_map(direction:, distance:, speed:) = @insns.push(@factory.scroll_map(direction: direction, distance: distance, speed: speed))
      def change_windowskin(name) = @insns.push(@factory.change_windowskin(name))
      def show_animation(character, animation) = @insns.push(@factory.show_animation(unwrap(character), animation))
      def recover_all(party = 0) = @insns.push(@factory.recover_all(party))
      def change_panorama(graphic:, hue: 0) = @insns.push(@factory.change_panorama(graphic: graphic, hue: hue))
      def change_fog(graphic:, hue: 0, opacity: 0, blending:, zoom:, sx: 0, sy: 0) = @insns.push(@factory.change_fog(graphic: graphic, hue: hue, opacity: opacity, blending: blending, zoom: zoom, sx: sx, sy: sy))
      def change_battleback(graphic:) = @insns.push(@factory.change_battleback(graphic: graphic))

      def show_picture(number:, graphic:, origin:, x: 0, y: 0, zoom_x: 100, zoom_y: 100, opacity: 255, blending:)
        if any_variable?(x, y)
          @insns.push(@factory.show_picture_variables(number: number, graphic: graphic, origin: origin, x: unwrap(x), y: unwrap(y), zoom_x: zoom_x, zoom_y: zoom_y, opacity: opacity, blending: blending))
        else
          @insns.push(@factory.show_picture(number: number, graphic: graphic, origin: origin, x: x, y: y, zoom_x: zoom_x, zoom_y: zoom_y, opacity: opacity, blending: blending))
        end
      end

      def move_picture(number:, frames:, origin:, x: 0, y: 0, zoom_x: 100, zoom_y: 100, opacity: 255, blending:)
        if any_variable?(x, y)
          @insns.push(@factory.move_picture_variables(number: number, frames: frames, origin: origin, x: unwrap(x), y: unwrap(y), zoom_x: zoom_x, zoom_y: zoom_y, opacity: opacity, blending: blending))
        else
          @insns.push(@factory.move_picture(number: number, frames: frames, origin: origin, x: x, y: y, zoom_x: zoom_x, zoom_y: zoom_y, opacity: opacity, blending: blending))
        end
      end

      def rotate_picture(number:, speed:) = @insns.push(@factory.rotate_picture(number: number, speed: speed))
      def erase_picture(number:) = @insns.push(@factory.erase_picture(number: number))
      def weather_effect(weather:, power:, frames:) = @insns.push(@factory.weather_effect(weather: weather, power: power, frames: frames))
      def change_transparent_flag(flag) = @insns.push(@factory.change_transparent_flag(flag))
      def change_save_access(flag) = @insns.push(@factory.change_save_access(flag))
      def change_menu_access(flag) = @insns.push(@factory.change_menu_access(flag))
      def change_encounter(flag) = @insns.push(@factory.change_encounter(flag))
      def prepare_transition() = @insns.push(@factory.prepare_transition)
      def execute_transition(graphic) = @insns.push(@factory.execute_transition(graphic))
      def call_menu_screen() = @insns.push(@factory.call_menu_screen)
      def call_save_screen() = @insns.push(@factory.call_save_screen)
      def game_over() = @insns.push(@factory.game_over)
      def title_screen() = @insns.push(@factory.title_screen)
      def memorize_bgm_bgs() = @insns.push(@factory.memorize_bgm_bgs)
      def restore_bgm_bgs() = @insns.push(@factory.restore_bgm_bgs)
      def start_timer(seconds) = @insns.push(@factory.start_timer(seconds))
      def stop_timer() = @insns.push(@factory.stop_timer)

      def command(code, *parameters) = @insns.push(@factory.command(code, *parameters))
    end

    class BranchExecutionContext < ExecutionContext
      def initialize(factory, parameters)
        super(factory)
        @parameters = parameters
      end

      def compile
        @parameters[:then] = @factory.compile_list(@insns)

        if @else
          @parameters[:else] = @else.compile
        end

        return @factory.condition(**@parameters)
      end

      # Commands

      def else(&block)
        @else = @factory.create_context(ExecutionContext, &block)
      end
    end

    class ChoiceContext
      include Context

      def initialize(factory)
        @choices = []
        @contexts = []
        @cancel = nil
        @cancelcode = nil
        @factory = factory
      end

      def compile
        params = {
          choices: @choices,
          cancellation: 0,
        }

        params[:choice1] = @contexts[0].compile if @contexts.size >= 1
        params[:choice2] = @contexts[1].compile if @contexts.size >= 2
        params[:choice3] = @contexts[2].compile if @contexts.size >= 3
        params[:choice4] = @contexts[3].compile if @contexts.size >= 4

        if @cancelcode
          params[:cancellation] = 5 # Branch
          params[:cancel] = @cancelcode.compile
        elsif @cancel.is_a?(Numeric)
          params[:cancellation] = @cancel
        end

        return @factory.show_choices(**params)
      end

      # Commands

      def choice(name, &block)
        @choices << name
        @contexts << @factory.create_context(ExecutionContext, &block)
      end

      def when_cancel(&block)
        @cancelcode = @factory.create_context(ExecutionContext, &block)
      end

      def default_choice(name, &block)
        if name == ""
          @cancel = @choices.length + 1
          return
        end
        choice(name, &block)
        @cancel = @choices.length
      end
    end

    class BattleContext
      include Context

      def initialize(factory, parameters)
        @win = nil
        @escape = nil
        @lose = nil
        @factory = factory
        @params = parameters
      end

      def compile
        win = @win ? @win.compile : []
        escape = @escape ? @escape.compile : nil
        lose = @lose ? @lose.compile : []
        return @factory.battle(parameters: @params, win: win, escape: escape, lose: lose)
      end

      # Commands

      def when_win(&block)
        @win = @factory.create_context(ExecutionContext, &block)
      end

      def when_escape(&block)
        @escape = @factory.create_context(ExecutionContext, &block)
      end

      def when_lose(&block)
        @lose = @factory.create_context(ExecutionContext, &block)
      end
    end

    class MoveRouteContext
      include Context

      def initialize(factory)
        @insns = []
        @factory = factory
      end

      def compile
        return @factory.compile_list(@insns)
      end

      # Commands

      def move_down() = @insns.push(@factory.move_down)
      def move_left() = @insns.push(@factory.move_left)
      def move_right() = @insns.push(@factory.move_right)
      def move_up() = @insns.push(@factory.move_up)
      def move_lower_left() = @insns.push(@factory.move_lower_left)
      def move_lower_right() = @insns.push(@factory.move_lower_right)
      def move_upper_left() = @insns.push(@factory.move_upper_left)
      def move_upper_right() = @insns.push(@factory.move_upper_right)
      def move_random() = @insns.push(@factory.move_random)
      def move_toward_player() = @insns.push(@factory.move_toward_player)
      def move_away_from_player() = @insns.push(@factory.move_away_from_player)
      def move_forward() = @insns.push(@factory.move_forward)
      def move_backward() = @insns.push(@factory.move_backward)
      def jump(x:, y:) = @insns.push(@factory.jump(x: x, y: y))
      def wait(frames) = @insns.push(@factory.route_wait(frames))
      def turn_down() = @insns.push(@factory.turn_down)
      def turn_left() = @insns.push(@factory.turn_left)
      def turn_right() = @insns.push(@factory.turn_right)
      def turn_up() = @insns.push(@factory.turn_up)
      def turn_right_90() = @insns.push(@factory.turn_right_90)
      def turn_left_90() = @insns.push(@factory.turn_left_90)
      def turn_180() = @insns.push(@factory.turn_180)
      def turn_right_or_left_90() = @insns.push(@factory.turn_right_or_left_90)
      def turn_random() = @insns.push(@factory.turn_random)
      def turn_toward_player() = @insns.push(@factory.turn_toward_player)
      def turn_away_from_player() = @insns.push(@factory.turn_away_from_player)
      def change_speed(speed) = @insns.push(@factory.change_speed(speed))
      def change_frequency(freq) = @insns.push(@factory.change_frequency(freq))
      def move_animation(state) = @insns.push(state == :ON ? @factory.walk_anim_on : @factory.walk_anim_off)
      def stop_animation(state) = @insns.push(state == :ON ? @factory.stop_anim_on : @factory.stop_anim_off)
      def direction_fix(state) = @insns.push(state == :ON ? @factory.direction_fix_on : @factory.direction_fix_off)
      def through(state) = @insns.push(state == :ON ? @factory.through_on : @factory.through_off)
      def always_on_top(state) = @insns.push(state == :ON ? @factory.always_on_top_on : @factory.always_on_top_off)
      def change_graphic(name: "", hue: 0, direction: :down, pattern: 0) = @insns.push(@factory.change_graphic(name: name, hue: hue, direction: direction, pattern: pattern))
      def remove_graphic = change_graphic
      def change_opacity(opacity) = @insns.push(@factory.change_opacity(opacity))
      def change_blending(blend) = @insns.push(@factory.change_blending(blend))
      def play_se(audio) = @insns.push(@factory.route_play_se(audio))
      def script(script) = @insns.push(@factory.route_script(script))

      def control_switches(switch, value) = set_switch(switch, state: value)
      def set_switch(switch, state:) = @insns.push(state == :ON ? @factory.switch_on(unwrap(switch)) : @factory.switch_off(unwrap(switch)))
      def command(code, *parameters) = @insns.push(@factory.move(code, *parameters))
    end
  end

  module Wrappers

    ### Proxies for passing around variables

    class ArraySyntax
      def [](id)
        return id
      end
    end

    class HolderProxy
      attr_reader :key

      def initialize(key)
        @key = key
      end

      # Enables creating ranges with holder proxies
      def <=>(other)
        other = other.key if other.is_a?(self)
        return @key <=> other
      end
    end

    class EventHolderProxy < HolderProxy
      attr_reader :event

      def initialize(event, key)
        @event = event
        @key = key
      end
    end

    ### End proxies

    class Variables
      attr_reader :context

      def initialize(context)
        @context = context
      end

      def [](idx)
        return Variable.new(idx)
      end

      def operate(idx, operator, value)
        if value.is_a?(Variable)
          @context.control_variables(idx, operator, variable: value.key)
        elsif value.is_a?(Range)
          @context.control_variables(idx, operator, random: value)
        elsif value.is_a?(ItemValue)
          @context.control_variables(idx, operator, item: value.key)
        elsif value.is_a?(ActorValue)
          @context.control_variables(idx, operator, actor: value.key)
        elsif value.is_a?(EnemyValue)
          @context.control_variables(idx, operator, enemy: value.key)
        elsif value.is_a?(CharacterValue)
          @context.control_variables(idx, operator, character: value.event, property: value.key)
        elsif value.is_a?(GlobalValue)
          @context.control_variables(idx, operator, property: value.key)
        elsif value.is_a?(Numeric)
          @context.control_variables(idx, operator, constant: value)
        end
      end

      def []=(idx, value)
        operator = "="
        operator, value = value if value.is_a?(Array)
        operate(idx, operator, value)
      end
    end

    class Switches
      attr_reader :context

      def initialize(context)
        @context = context
      end

      def [](idx)
        return Switch.new(idx)
      end

      def []=(idx, value)
        @context.control_switches(idx, value)
      end
    end

    class SelfSwitches
      attr_reader :event
      attr_reader :context

      def initialize(event, context)
        @event = event
        @context = context
      end

      def [](idx)
        return SelfSwitch.new(event, idx)
      end
    end

    class OwnSelfSwitches < SelfSwitches
      def initialize(context)
        super(:This, context)
      end

      def []=(idx, value)
        @context.control_self_switch(idx, value)
      end
    end

    class Items
      attr_reader :context

      def initialize(context)
        @context = context
      end

      def [](idx)
        return ItemValue.new(idx)
      end
    end

    class Actors
      attr_reader :context

      def initialize(context)
        @context = context
      end

      def [](idx)
        return ActorValue.new(idx)
      end
    end

    class Enemies
      attr_reader :context

      def initialize(context)
        @context = context
      end

      def [](idx)
        return EnemyValue.new(idx)
      end
    end

    class SelfSwitches
      attr_reader :event
      attr_reader :context

      def initialize(event, context)
        @event = event
        @context = context
      end

      def [](idx)
        return SelfSwitch.new(@event, idx)
      end
    end

    class EventProxy
      attr_reader :event
      attr_reader :context

      def initialize(context, event)
        @context = context
        @event = event
      end

      def self_switch() = SelfSwitches.new(@event, @context)

      def x() = CharacterValue.new(@event, :map_x)
      def y() = CharacterValue.new(@event, :map_y)
      def direction() = CharacterValue.new(@event, :direction)
      def screen_x() = CharacterValue.new(@event, :screen_x)
      def screen_y() = CharacterValue.new(@event, :screen_y)
      def terrain_tag() = CharacterValue.new(@event, :terrain_tag)

      def set_location(x:, y:, direction:) = @context.event_location(self, x: x, y: y, direction: direction)
      def swap_location(target:, direction:) = @context.event_location_swap(self, target: target, direction: direction)
      def route(repeat: false, skippable: false, &block) = @context.set_move_route(self, repeat: repeat, skippable: skippable, &block)
      def animation(animation) = @context.show_animation(self, animation)
    end

    class OwnEventProxy < EventProxy
      def initialize(context)
        super(context, 0)
      end

      def self_switch() = OwnSelfSwitches.new(@context)
    end

    class PlayerEventProxy < EventProxy
      def initialize(context)
        super(context, -1)
      end

      def self_switch() = OwnSelfSwitches.new(@context)

      def gold() = GoldValue.new(:gold)

      def gold=(operation)
        raise "Gold cannot be directly set via an event command" unless operation.is_a?(Array)
        operator, value = operation
        @context.change_gold(operator, value)
      end
    end

    class EventSourceProxy
      attr_reader :context

      def initialize(context)
        @context = context
      end

      def [](idx)
        return EventProxy.new(context, @context.character(idx))
      end
    end

    class ItemValue < HolderProxy; end
    class ActorValue < HolderProxy; end
    class EnemyValue < HolderProxy; end

    class CharacterValue < EventHolderProxy; end
    class Variable < HolderProxy
      def +(value) = ["+=", value]
      def -(value) = ["-=", value]
      def *(value) = ["*=", value]
      def /(value) = ["/=", value]
      def %(value) = ["%=", value]

      def <(value)  = [self, "<",  value]
      def <=(value) = [self, "<=", value]
      def ==(value) = [self, "==", value]
      def >=(value) = [self, ">=", value]
      def >(value)  = [self, ">",  value]
      def !=(value) = [self, "!=", value]
    end
    class Switch < HolderProxy
      def ==(value) = [self, value]
    end
    class SelfSwitch < EventHolderProxy
      def ==(value) = [self, value]
    end

    class GlobalValue < HolderProxy; end
    class ComparableValue < GlobalValue
      def <=(value) = [self, "<=", value]
      def >=(value) = [self, ">=", value]
    end
    class TimerValue < ComparableValue
    end
    class GoldValue < ComparableValue
      def +(value) = ["+=", value]
      def -(value) = ["-=", value]
    end
  end
end
