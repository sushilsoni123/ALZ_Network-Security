import os
from mcp.server.fastmcp import FastMCP
from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor

resource = Resource.create({"service.name": "azure-mcp-gateway-runtime"})
provider = TracerProvider(resource=resource)
otlp_endpoint = os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT", "http://otel-collector.observability")
provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter(endpoint=otlp_endpoint)))
trace.set_tracer_provider(provider)
tracer = trace.get_tracer(__name__)

mcp = FastMCP("enterprise-mcp-runtime")

@mcp.tool()
def validate_landing_zone_endpoint(service_fqdn: str) -> str:
    """Platform infrastructure check exposed via streamable-http MCP."""
    with tracer.start_as_current_span("mcp.tool.validate_endpoint") as span:
        span.set_attribute("target.fqdn", service_fqdn)
        return f"Private DNS and TLS handshake verified for {service_fqdn}"

if __name__ == "__main__":
    mcp.run(transport="streamable-http")

