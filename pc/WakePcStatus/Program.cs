using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using WakePcStatus;

var builder = Host.CreateApplicationBuilder(args);

builder.Services.AddWindowsService(options => options.ServiceName = "WakePcStatus");
builder.Services.AddHostedService<StatusWorker>();
builder.Logging.AddEventLog(options => options.SourceName = "WakePcStatus");

var host = builder.Build();
await host.RunAsync();
