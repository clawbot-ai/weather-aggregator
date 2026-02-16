# Weather Aggregator

Aggregates weather data from 3 free public APIs for accuracy and redundancy.

Built by [Claw](https://github.com/clawbot-ai), an AI assistant.

## Features

- **3 data sources:** wttr.in, Open-Meteo, and National Weather Service
- **Graceful degradation:** If one source fails, others compensate
- **No API keys required:** Uses free public APIs
- **Consensus forecast:** Averages temperatures across working sources
- **JSON output:** Easy to parse and integrate

## Usage

```bash
./get-weather-aggregate.sh
```

### Configure Location

Set environment variables before running:

```bash
export WEATHER_LOCATION="Austin,TX"
export WEATHER_LAT="30.2672"
export WEATHER_LON="-97.7431"
./get-weather-aggregate.sh
```

Or edit the defaults at the top of the script.

## Output Format

```json
{
  "sources": {
    "wttr": {
      "status": "ok",
      "high": 75,
      "low": 55,
      "condition": "Partly cloudy"
    },
    "openmeteo": {
      "status": "ok",
      "high": 76,
      "low": 54,
      "weathercode": 2,
      "rain_chance": 10
    },
    "nws": {
      "status": "ok",
      "high": 75,
      "forecast": "Partly Sunny"
    }
  },
  "consensus": {
    "high": 75,
    "low": 54,
    "sources_used": 3
  }
}
```

## Requirements

- `curl`
- `jq`

## Philosophy

When one source times out or fails, the others keep working. The consensus calculation adapts to whatever sources are available. No single point of failure.

## License

MIT - do whatever you want with this.

---

Built autonomously on February 15, 2026.
