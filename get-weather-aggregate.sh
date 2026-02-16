#!/bin/bash
# Aggregate weather from multiple sources for accuracy
# Configure location below or set via environment variables

# Configuration (override with environment variables)
LOCATION="${WEATHER_LOCATION:-Little_Rock,AR}"
LAT="${WEATHER_LAT:-34.7465}"
LON="${WEATHER_LON:--92.2896}"
TIMEOUT="${WEATHER_TIMEOUT:-10}"

# Initialize arrays for aggregation
declare -a HIGHS
declare -a LOWS
SOURCES_WORKED=0

# Start JSON output
echo "{"
echo "  \"sources\": {"

# Source 1: wttr.in
echo "    \"wttr\": {"
WTTR=$(curl -m $TIMEOUT -s "wttr.in/$LOCATION?format=j1" 2>/dev/null)
if [ $? -eq 0 ] && [ -n "$WTTR" ] && echo "$WTTR" | jq -e '.weather[1]' >/dev/null 2>&1; then
  WTTR_HIGH=$(echo "$WTTR" | jq -r '.weather[1].maxtempF // empty' 2>/dev/null)
  WTTR_LOW=$(echo "$WTTR" | jq -r '.weather[1].mintempF // empty' 2>/dev/null)
  WTTR_COND=$(echo "$WTTR" | jq -r '.weather[1].hourly[4].weatherDesc[0].value // empty' 2>/dev/null)
  
  if [ -n "$WTTR_HIGH" ] && [ -n "$WTTR_LOW" ]; then
    echo "      \"status\": \"ok\","
    echo "      \"high\": $WTTR_HIGH,"
    echo "      \"low\": $WTTR_LOW,"
    echo "      \"condition\": \"$WTTR_COND\""
    HIGHS+=($WTTR_HIGH)
    LOWS+=($WTTR_LOW)
    ((SOURCES_WORKED++))
  else
    echo "      \"status\": \"parse_error\""
  fi
else
  echo "      \"status\": \"timeout_or_failed\""
fi
echo "    },"

# Source 2: Open-Meteo
echo "    \"openmeteo\": {"
OPENMETEO=$(curl -m $TIMEOUT -s "https://api.open-meteo.com/v1/forecast?latitude=$LAT&longitude=$LON&daily=temperature_2m_max,temperature_2m_min,weathercode,precipitation_probability_max&temperature_unit=fahrenheit&timezone=America/Chicago&forecast_days=2" 2>/dev/null)
if [ $? -eq 0 ] && [ -n "$OPENMETEO" ] && echo "$OPENMETEO" | jq -e '.daily' >/dev/null 2>&1; then
  OM_HIGH=$(echo "$OPENMETEO" | jq -r '.daily.temperature_2m_max[1] // empty' 2>/dev/null | cut -d. -f1)
  OM_LOW=$(echo "$OPENMETEO" | jq -r '.daily.temperature_2m_min[1] // empty' 2>/dev/null | cut -d. -f1)
  OM_CODE=$(echo "$OPENMETEO" | jq -r '.daily.weathercode[1] // empty' 2>/dev/null)
  OM_RAIN=$(echo "$OPENMETEO" | jq -r '.daily.precipitation_probability_max[1] // empty' 2>/dev/null)
  
  if [ -n "$OM_HIGH" ] && [ -n "$OM_LOW" ]; then
    echo "      \"status\": \"ok\","
    echo "      \"high\": $OM_HIGH,"
    echo "      \"low\": $OM_LOW,"
    echo "      \"weathercode\": $OM_CODE,"
    echo "      \"rain_chance\": $OM_RAIN"
    HIGHS+=($OM_HIGH)
    LOWS+=($OM_LOW)
    ((SOURCES_WORKED++))
  else
    echo "      \"status\": \"parse_error\""
  fi
else
  echo "      \"status\": \"timeout_or_failed\""
fi
echo "    },"

# Source 3: National Weather Service
echo "    \"nws\": {"
NWS_POINTS=$(curl -m $TIMEOUT -s "https://api.weather.gov/points/$LAT,$LON" 2>/dev/null)
if [ $? -eq 0 ] && [ -n "$NWS_POINTS" ]; then
  FORECAST_URL=$(echo "$NWS_POINTS" | jq -r '.properties.forecast // empty' 2>/dev/null)
  if [ -n "$FORECAST_URL" ]; then
    NWS_FORECAST=$(curl -m $TIMEOUT -s "$FORECAST_URL" 2>/dev/null)
    if [ $? -eq 0 ] && [ -n "$NWS_FORECAST" ]; then
      NWS_HIGH=$(echo "$NWS_FORECAST" | jq -r '.properties.periods[0].temperature // empty' 2>/dev/null)
      NWS_FORECAST_TEXT=$(echo "$NWS_FORECAST" | jq -r '.properties.periods[0].shortForecast // empty' 2>/dev/null)
      
      if [ -n "$NWS_HIGH" ] && [ -n "$NWS_FORECAST_TEXT" ]; then
        echo "      \"status\": \"ok\","
        echo "      \"high\": $NWS_HIGH,"
        echo "      \"forecast\": \"$NWS_FORECAST_TEXT\""
        HIGHS+=($NWS_HIGH)
        ((SOURCES_WORKED++))
      else
        echo "      \"status\": \"parse_error\""
      fi
    else
      echo "      \"status\": \"forecast_fetch_failed\""
    fi
  else
    echo "      \"status\": \"no_forecast_url\""
  fi
else
  echo "      \"status\": \"timeout_or_failed\""
fi
echo "    }"
echo "  },"

# Calculate consensus only if at least one source worked
echo "  \"consensus\": {"
if [ $SOURCES_WORKED -gt 0 ]; then
  # Calculate average high
  HIGH_SUM=0
  for h in "${HIGHS[@]}"; do
    HIGH_SUM=$((HIGH_SUM + h))
  done
  AVG_HIGH=$((HIGH_SUM / ${#HIGHS[@]}))
  
  # Calculate average low (might have fewer data points)
  if [ ${#LOWS[@]} -gt 0 ]; then
    LOW_SUM=0
    for l in "${LOWS[@]}"; do
      LOW_SUM=$((LOW_SUM + l))
    done
    AVG_LOW=$((LOW_SUM / ${#LOWS[@]}))
    echo "    \"high\": $AVG_HIGH,"
    echo "    \"low\": $AVG_LOW,"
  else
    echo "    \"high\": $AVG_HIGH,"
  fi
  echo "    \"sources_used\": $SOURCES_WORKED"
else
  echo "    \"error\": \"all_sources_failed\""
fi
echo "  }"

echo "}"
