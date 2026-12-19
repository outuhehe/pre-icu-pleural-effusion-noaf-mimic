# Optional container for the NOAF code package.
# DuckDB runs in process; mount your local Parquet/CSV data folder at /data.
# Example (Linux):
#   docker build -t noaf-code:1.0 .
#   docker run --rm -v /path/to/noaf_data:/data noaf-code:1.0
# ASCII only.

FROM rocker/r-ver:4.6.1

RUN apt-get update \
    && apt-get install -y --no-install-recommends python3 python3-pip \
    && rm -rf /var/lib/apt/lists/*
RUN python3 -m pip install --no-cache-dir duckdb==1.4.3

WORKDIR /app
COPY renv.lock /app/renv.lock
RUN Rscript -e "install.packages('renv', repos='https://cloud.r-project.org'); renv::restore(lockfile='/app/renv.lock', library='/usr/local/lib/R/site-library', prompt=FALSE)"
COPY . /app

ENTRYPOINT ["python3", "code/run_noaf_all.py", "--data-dir", "/data"]