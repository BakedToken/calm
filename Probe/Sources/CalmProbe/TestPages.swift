import Foundation

/// Pages made by the app. `.test` addresses never exist on the internet.
enum TestPages {
    static let loginURL = URL(string: "https://probe.test/login")!
    static let microphoneURL = URL(string: "https://probe.test/microphone")!

    static let login = page(
        title: "Login test",
        body: """
            <p>Use a made-up login. Nothing typed here is sent anywhere.</p>
            <form id="login">
              <p><label>Username<br><input name="username" autocomplete="username"></label></p>
              <p><label>Password<br><input name="password" type="password" autocomplete="current-password"></label></p>
              <button>Sign in</button>
            </form>
            <p id="result" role="status"></p>
            <script>
              document.getElementById('login').addEventListener('submit', (event) => {
                event.preventDefault();
                document.getElementById('result').textContent = 'Signed in';
              });
            </script>
            """)

    static let microphone = page(
        title: "Microphone test",
        body: """
            <p>Nothing is recorded or sent anywhere.</p>
            <button id="ask">Use the microphone</button>
            <p id="result" role="status"></p>
            <script>
              document.getElementById('ask').addEventListener('click', async () => {
                const result = document.getElementById('result');
                try {
                  const stream = await navigator.mediaDevices.getUserMedia({audio: true});
                  stream.getTracks().forEach((track) => track.stop());
                  result.textContent = 'Allowed';
                } catch (error) {
                  result.textContent = 'Refused (' + error.name + ')';
                }
              });
            </script>
            """)

    private static func page(title: String, body: String) -> String {
        """
        <!doctype html>
        <html lang="en">
        <meta charset="utf-8">
        <title>\(title)</title>
        <style>
          :root { color-scheme: light dark; }
          body { font: 16px/1.5 -apple-system, sans-serif; max-width: 30em; margin: 3em auto; padding: 0 1em; }
          input, button { font: inherit; }
        </style>
        <h1>\(title)</h1>
        \(body)
        </html>
        """
    }
}
