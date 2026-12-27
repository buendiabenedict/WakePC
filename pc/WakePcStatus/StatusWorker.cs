using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using System.Net;
using System.Net.Sockets;
using System.Text;

namespace WakePcStatus;

public sealed class StatusWorker : BackgroundService
{
    private const int Port = 47821;
    private readonly ILogger<StatusWorker> _logger;

    public StatusWorker(ILogger<StatusWorker> logger)
    {
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        var listener = new TcpListener(IPAddress.Any, Port);
        listener.Start();
        _logger.LogInformation("WakePC status listening on port {Port}", Port);

        try
        {
            while (!stoppingToken.IsCancellationRequested)
            {
                TcpClient client;
                try
                {
                    client = await listener.AcceptTcpClientAsync();
                }
                catch (OperationCanceledException)
                {
                    break;
                }

                _ = Task.Run(() => HandleClientAsync(client, stoppingToken));
            }
        }
        finally
        {
            listener.Stop();
        }
    }

    private static async Task HandleClientAsync(TcpClient client, CancellationToken stoppingToken)
    {
        using (client)
        using (var timeout = CancellationTokenSource.CreateLinkedTokenSource(stoppingToken))
        {
            timeout.CancelAfter(2000);
            client.ReceiveTimeout = 2000;
            client.SendTimeout = 2000;

            using NetworkStream stream = client.GetStream();
            var buffer = new byte[2048];
            int read;
            try
            {
                read = await stream.ReadAsync(buffer, timeout.Token);
            }
            catch (OperationCanceledException)
            {
                return;
            }
            catch (IOException)
            {
                return;
            }
            catch (SocketException)
            {
                return;
            }

            if (read <= 0)
            {
                return;
            }

            string request = Encoding.ASCII.GetString(buffer, 0, read);
            string response;
            if (request.StartsWith("GET /status ", StringComparison.OrdinalIgnoreCase) ||
                request.StartsWith("GET /health ", StringComparison.OrdinalIgnoreCase))
            {
                response = "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 2\r\nConnection: close\r\n\r\nOK";
            }
            else
            {
                response = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
            }

            byte[] bytes = Encoding.ASCII.GetBytes(response);
            try
            {
                await stream.WriteAsync(bytes, timeout.Token);
                await stream.FlushAsync(timeout.Token);
            }
            catch (IOException)
            {
            }
            catch (SocketException)
            {
            }
            catch (OperationCanceledException)
            {
            }
        }
    }
}
