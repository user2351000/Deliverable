const fs = require("node:fs");
const http = require("node:http");

const stopToken = process.env.STOP_TOKEN;
const stopRequestFile = process.env.STOP_REQUEST_FILE;
const desktopPort = Number(process.env.DESKTOP_PORT ?? "3000");
const proxyPort = Number(process.env.PROXY_PORT ?? "8080");

if (!stopToken || !stopRequestFile || !Number.isInteger(desktopPort) || !Number.isInteger(proxyPort)) {
  throw new Error("The desktop proxy configuration is incomplete.");
}

function getPath(requestUrl) {
  try {
    return new URL(requestUrl ?? "/", "http://localhost").pathname;
  } catch {
    return null;
  }
}

function writeRawResponse(socket, response) {
  socket.write(
    `HTTP/${response.httpVersion} ${response.statusCode} ${response.statusMessage ?? ""}\r\n`,
  );
  for (let index = 0; index < response.rawHeaders.length; index += 2) {
    socket.write(`${response.rawHeaders[index]}: ${response.rawHeaders[index + 1]}\r\n`);
  }
  socket.write("\r\n");
}

const server = http.createServer((request, response) => {
  const path = getPath(request.url);

  if (path === "/health") {
    response.writeHead(200, { "content-type": "text/plain; charset=utf-8" });
    response.end("ok\n");
    return;
  }

  if (request.method === "GET" && path === `/stop/${stopToken}`) {
    try {
      fs.writeFileSync(stopRequestFile, "stop\n", { flag: "wx" });
    } catch (error) {
      if (error.code !== "EEXIST") {
        console.error(`Could not record graceful stop request: ${error.message}`);
        response.writeHead(500, { "content-type": "text/plain; charset=utf-8" });
        response.end("Could not request a graceful stop.\n");
        return;
      }
    }

    response.writeHead(202, { "content-type": "text/plain; charset=utf-8" });
    response.end("Stop requested. The session will finish saving and shut down.\n");
    return;
  }

  const proxy = http.request(
    {
      hostname: "127.0.0.1",
      port: desktopPort,
      method: request.method,
      path: request.url,
      headers: request.headers,
    },
    (upstreamResponse) => {
      response.writeHead(upstreamResponse.statusCode ?? 502, upstreamResponse.headers);
      upstreamResponse.pipe(response);
    },
  );

  proxy.on("error", (error) => {
    console.error(`Desktop proxy request failed: ${error.message}`);
    if (!response.headersSent) {
      response.writeHead(502, { "content-type": "text/plain; charset=utf-8" });
    }
    response.end("Desktop service is unavailable.\n");
  });
  request.pipe(proxy);
});

server.on("upgrade", (request, socket, head) => {
  const proxy = http.request({
    hostname: "127.0.0.1",
    port: desktopPort,
    method: request.method,
    path: request.url,
    headers: request.headers,
  });

  proxy.on("upgrade", (response, upstream, upstreamHead) => {
    writeRawResponse(socket, response);
    if (upstreamHead.length > 0) upstream.write(upstreamHead);
    if (head.length > 0) upstream.write(head);
    socket.on("error", () => upstream.destroy());
    upstream.on("error", () => socket.destroy());
    upstream.pipe(socket);
    socket.pipe(upstream);
  });

  proxy.on("response", (response) => {
    writeRawResponse(socket, response);
    response.pipe(socket);
  });

  proxy.on("error", (error) => {
    console.error(`Desktop WebSocket proxy failed: ${error.message}`);
    socket.destroy();
  });
  proxy.end();
});

server.listen(proxyPort, "127.0.0.1", () => {
  console.log(`Desktop proxy listening on 127.0.0.1:${proxyPort}`);
});
