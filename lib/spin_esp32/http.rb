# frozen_string_literal: true

module SpinEsp32
  if RUBY_ENGINE == "spinel"
    # The C side of Http. Off the board there is none.
    module HttpNative
      ffi_source <<~C
        #ifdef ESP_PLATFORM
        extern int spin_esp32_http_request(const char *method, const char *url, const char *headers, const char *body);
        extern int spin_esp32_http_busy(void);
        extern int spin_esp32_http_status(void);
        extern const char *spin_esp32_http_body(void);
        extern const char *spin_esp32_http_problem(void);
        #else
        int spin_esp32_http_request(const char *method, const char *url, const char *headers, const char *body) { return 0; }
        int spin_esp32_http_busy(void) { return 0; }
        int spin_esp32_http_status(void) { return 0; }
        const char *spin_esp32_http_body(void) { return ""; }
        const char *spin_esp32_http_problem(void) { return "no board"; }
        #endif
      C
      ffi_func :spin_esp32_http_request, %i[str str str str], :bool
      ffi_func :spin_esp32_http_busy, [], :bool
      ffi_func :spin_esp32_http_status, [], :int
      ffi_func :spin_esp32_http_body, [], :str
      ffi_func :spin_esp32_http_problem, [], :str
    end
  else
    module HttpNative
      def self.spin_esp32_http_request(_method, _url, _headers, _body) = false
      def self.spin_esp32_http_busy = false
      def self.spin_esp32_http_status = 0
      def self.spin_esp32_http_body = ""
      def self.spin_esp32_http_problem = "no board"
    end
  end

  # Asks a server over HTTPS or HTTP, once the board is in a network: see Wifi. Nothing here waits. The board has one request
  # at a time, whichever object asks. Certificates are checked against those of
  # Mozilla, but not their dates: Arduino's ESP-IDF is built without that. Off the board every request is refused.
  class Http
    # Starts a request. False when another one goes on, or when there is no memory. body: text without NUL.
    def request(method, url, headers = {}, body = "")
      lines = headers.map { |name, value| "#{name}: #{value}" }.join("\n")
      HttpNative.spin_esp32_http_request(method, url, lines, body)
    end

    # Whether the request goes on, for 10 seconds without a word from the server at most.
    def busy? = HttpNative.spin_esp32_http_busy

    # What the server said: 200, 404 and so on. 0 without an answer. A redirect is not followed.
    def status = HttpNative.spin_esp32_http_status

    # The text that came with it, 512 KB at most.
    def body = HttpNative.spin_esp32_http_body

    # Why there is no answer, or "".
    def problem = HttpNative.spin_esp32_http_problem
  end
end
