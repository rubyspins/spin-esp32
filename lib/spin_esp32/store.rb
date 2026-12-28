# frozen_string_literal: true

module SpinEsp32
  if RUBY_ENGINE == "spinel"
    # The C side of Store. Off the board there is none.
    module StoreNative
      ffi_source <<~C
        #ifdef ESP_PLATFORM
        int spin_esp32_store_there(void) { return 1; }
        extern const char *spin_esp32_store_read(const char *space, const char *key, const char *otherwise);
        extern int spin_esp32_store_write(const char *space, const char *key, const char *text);
        extern int spin_esp32_store_read_integer(const char *space, const char *key, int otherwise);
        extern int spin_esp32_store_write_integer(const char *space, const char *key, int number);
        extern int spin_esp32_store_delete(const char *space, const char *key);
        #else
        int spin_esp32_store_there(void) { return 0; }
        const char *spin_esp32_store_read(const char *space, const char *key, const char *otherwise) { return otherwise; }
        int spin_esp32_store_write(const char *space, const char *key, const char *text) { return 0; }
        int spin_esp32_store_read_integer(const char *space, const char *key, int otherwise) { return otherwise; }
        int spin_esp32_store_write_integer(const char *space, const char *key, int number) { return 0; }
        int spin_esp32_store_delete(const char *space, const char *key) { return 0; }
        #endif
      C
      ffi_func :spin_esp32_store_there, [], :bool
      ffi_func :spin_esp32_store_read, %i[str str str], :str
      ffi_func :spin_esp32_store_write, %i[str str str], :bool
      ffi_func :spin_esp32_store_read_integer, %i[str str int], :int
      ffi_func :spin_esp32_store_write_integer, %i[str str int], :bool
      ffi_func :spin_esp32_store_delete, %i[str str], :bool
    end
  else
    module StoreNative
      def self.spin_esp32_store_there = false
      def self.spin_esp32_store_read(_space, _key, otherwise) = otherwise
      def self.spin_esp32_store_write(_space, _key, _text) = false
      def self.spin_esp32_store_read_integer(_space, _key, otherwise) = otherwise
      def self.spin_esp32_store_write_integer(_space, _key, _number) = false
      def self.spin_esp32_store_delete(_space, _key) = false
    end
  end

  # Texts and numbers that stay when the board is switched off. Off the board they stay until the program ends.
  #
  #   store = SpinEsp32::Store.new("clock")
  #   store.write("zone", "Asia/Tokyo")
  #   store.read("zone", "UTC")
  class Store
    LONGEST = 15

    # name: programs with the same name share their values. At most 15 bytes, like each key.
    def initialize(name)
      @name = checked(name)
      @there = StoreNative.spin_esp32_store_there
      @texts = { "" => "" }
      @numbers = { "" => 0 }
    end

    def read(key, otherwise = "")
      checked(key)
      @there ? StoreNative.spin_esp32_store_read(@name, key, otherwise) : @texts.fetch(key, otherwise)
    end

    # At most 3999 bytes, and no NUL. False when the board could not keep it; the console says why.
    def write(key, text)
      checked(key)
      return StoreNative.spin_esp32_store_write(@name, key, text) if @there

      @texts[key] = text
      true
    end

    def read_integer(key, otherwise = 0)
      checked(key)
      @there ? StoreNative.spin_esp32_store_read_integer(@name, key, otherwise) : @numbers.fetch(key, otherwise)
    end

    # 32 bits.
    def write_integer(key, number)
      checked(key)
      return StoreNative.spin_esp32_store_write_integer(@name, key, number) if @there

      @numbers[key] = number
      true
    end

    def delete(key)
      checked(key)
      return StoreNative.spin_esp32_store_delete(@name, key) if @there

      @texts.delete(key)
      @numbers.delete(key)
      true
    end

    private

    def checked(key)
      return key if key.bytesize.between?(1, LONGEST)

      raise ArgumentError, "a key has 1 to #{LONGEST} bytes: #{key.inspect}"
    end
  end
end
