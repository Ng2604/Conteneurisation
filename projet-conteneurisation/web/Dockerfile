FROM python:3.12-alpine

WORKDIR /app

RUN pip install --no-cache-dir --break-system-packages flask psycopg2-binary

COPY app.py /app/app.py
COPY templates /app/templates

EXPOSE 80

CMD ["python", "app.py"]
