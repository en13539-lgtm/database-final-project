-- Library Management System
-- Database and schema initialization

CREATE DATABASE library_management;

\connect library_management

CREATE SCHEMA library;

SET search_path TO library, public;